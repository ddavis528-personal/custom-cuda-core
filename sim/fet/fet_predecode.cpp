//===-- fet_predecode.cpp - FET's predecode -------------------------------===//
//
// ISA v1.9 (pinned compiler snapshot), by section:
//   section 2: length in [1:0] (00 32-bit, 01 J, 10 K, 11 48-bit); format tag
//     in [5:2] at 32 and 48 bits.
//   Format K (class 10): opcode [7:2]; 48 chwidth, 49 bra.short, 50
//     call.short (offset [15:8], halfwords), 52 bar.wait, 53 ret, 54 exit.
//   Format E (tag 1010, 32-bit only): opcode [10:6]; 00000 bra (offset
//     [31:11], 21 bits), 00001 bra.pred (offset {[31:30], [26:11]}, 18 bits),
//     00010 call (offset [31:15], 17 bits), 00100 bar.wait.phase, 00101
//     nanowait, 00111 mwait.
//   Format M (tag 1001): every atomic and CAS is two slots (TI's slots TWO).
//   Format I (tag 1110), subop [7:6] 00: chwidth.multi, register mask [23:8],
//     one slot per register (MASK_POP).
//   Formats D and D' (tags 1000, 1101): opcodes 01000-01011 (ld.pred,
//     st.pred, global and shared) and, in D, 10010-10011 (the .local forms)
//     carry a predicate mask in [14:11], one slot per predicate (MASK_POP).
// Target = PC + length + 2 x offset (Format E's offset base, normative).
// The kind and the slot count are the opcode table's (F15 (14) (f); FA rev
// 96, EI-16; TI-896, TI-901): the row predecodeOfWord finds by the opcode
// alone (the fixed bits within [10:0]), its fet_kind, and slotsOfWord, the
// one count FET charges and DEC pads a refused word to (FI-18 (a)). A word
// no row claims is none, one slot. The format decode below gives a jump's
// or branch's offset; for a known opcode its kind and slots agree with the
// table's (FI-19), and the control predecode-format puts them back.
//===----------------------------------------------------------------------===//
#include "fet_predecode.h"

#include "stub.h"

#include <algorithm>
#include <array>
#include <cstring>

namespace ccv {
namespace fet {

const char *kindName(Kind k) {
  switch (k) {
  case Kind::None: return "none";
  case Kind::Branch: return "branch";
  case Kind::Jump: return "jump";
  case Kind::Ret: return "ret";
  case Kind::BarWait: return "bar_wait";
  case Kind::TimedWait: return "timed_wait";
  case Kind::Exit: return "exit";
  case Kind::Chwidth: return "chwidth";
  }
  return "?";
}

static int64_t sext(uint64_t v, unsigned bits) {
  const uint64_t m = uint64_t(1) << (bits - 1);
  v &= (m << 1) - 1;
  return int64_t(v ^ m) - int64_t(m);
}

static unsigned pop(uint64_t v) { return unsigned(__builtin_popcountll(v)); }

static Pre formatDecode(uint64_t w, const char *brk) {
  Pre p;
  const unsigned lc = unsigned(w & 3u);
  p.bytes = lengthOf(uint16_t(w));
  // predecode-len: a 16-bit J instruction read as 32 bits.
  if (std::strcmp(brk, "predecode-len") == 0 && lc == 1) p.bytes = 4;
  if (lc == 1) return p;   // Format J: compressed accumulate
  if (lc == 2) {           // Format K
    switch (unsigned(w >> 2) & 63u) {
    case 48: p.kind = Kind::Chwidth; break;
    case 49:
    case 50: p.kind = Kind::Jump; p.off = sext(w >> 8, 8); break;
    case 52: p.kind = Kind::BarWait; break;
    case 53: p.kind = Kind::Ret; break;
    case 54: p.kind = Kind::Exit; break;
    default: break;
    }
    return p;
  }
  const unsigned tag = unsigned(w >> 2) & 15u;
  const unsigned op5 = unsigned(w >> 6) & 31u;
  switch (tag) {
  case 0xA:   // Format E: 32-bit only
    if (lc != 0) break;
    switch (op5) {
    case 0: p.kind = Kind::Jump; p.off = sext(w >> 11, 21); break;
    case 1:
      p.kind = Kind::Branch;
      p.off = sext(((w >> 11) & 0xffffu) | (((w >> 30) & 3u) << 16), 18);
      break;
    case 2: p.kind = Kind::Jump; p.off = sext(w >> 15, 17); break;
    case 4: p.kind = Kind::BarWait; break;
    case 5:
    case 7: p.kind = Kind::TimedWait; break;
    default: break;
    }
    break;
  case 0x9: p.slots = 2; break;   // Format M
  case 0xE:                       // Format I
    if ((op5 & 3u) == 0) {
      p.kind = Kind::Chwidth;
      // An empty mask is one slot (F15 (14) (e), FET tab rev 118).
      p.slots = std::max(pop((w >> 8) & 0xffffu), 1u);
    }
    break;
  case 0x8:
  case 0xD:
    if ((op5 >= 8 && op5 <= 11) || (tag == 0x8 && (op5 == 18 || op5 == 19)))
      p.slots = pop((w >> 11) & 15u);
    break;
  default: break;
  }
  return p;
}

/// predecodeOfWord reads only the bits within kPredecodeBits, so one lookup
/// per value of them serves every word.
static const skel::OpEnc *rowOf(uint64_t w) {
  static const auto table = [] {
    std::array<const skel::OpEnc *, skel::kPredecodeBits + 1> t{};
    for (uint64_t v = 0; v <= skel::kPredecodeBits; ++v) t[v] = skel::predecodeOfWord(v);
    return t;
  }();
  return table[w & skel::kPredecodeBits];
}

Pre predecode(uint64_t w, const char *brk) {
  Pre p = formatDecode(w, brk);
  // predecode-format: the format's own kind and slots, the table unread.
  if (std::strcmp(brk, "predecode-format") == 0) return p;
  const uint64_t lw = p.bytes >= 8 ? w : w & ((uint64_t(1) << (8 * p.bytes)) - 1);
  const skel::OpEnc *e = rowOf(lw);
  p.kind = e ? Kind(skel::kOps[e->opcode - 1].fet_kind) : Kind::None;
  p.slots = skel::slotsOfWord(lw, p.bytes);
  if (p.kind != Kind::Jump && p.kind != Kind::Branch) p.off = 0;
  p.call = e && p.kind == Kind::Jump && skel::kOps[e->opcode - 1].gdst;
  return p;
}

} // namespace fet
} // namespace ccv
