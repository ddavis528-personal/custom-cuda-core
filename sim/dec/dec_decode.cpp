//===-- dec_decode.cpp - DEC's decode of an instruction word --------------===//
//
// See dec_decode.h. buildUops() fills ccv_dec_ooe_uop's fields as the
// skeleton's stub DEC does (kernel.cpp, Dec::decode: A-66, A-68, A-75, TI-1,
// TI-36, TI-39 and the rows' comments there), from the word's fields where
// the stub reads ccv-sim's record. The stub's negative controls (k_.brk) are
// the stub's and are not repeated here.
//===----------------------------------------------------------------------===//
#include "dec_decode.h"

#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <iterator>
#include <string_view>
#include <utility>

namespace ccv {
namespace skel {
namespace decw {

namespace {

/// A field's value and its width, from the entry's own masks.
uint64_t fieldOf(const OpEnc &e, const char *var, uint64_t w, unsigned &width) {
  for (unsigned i = 0; i != e.nfields; ++i)
    if (std::string_view(e.fields[i].var) == var) {
      width = unsigned(__builtin_popcountll(e.fields[i].mask));
      return encField(e, var, w);
    }
  width = 0;
  return 0;
}

int64_t sext(uint64_t v, unsigned width) {
  if (!width || width >= 64) return int64_t(v);
  const uint64_t m = 1ull << (width - 1);
  return int64_t((v ^ m) - m);
}

std::string fmt(const char *f, ...) __attribute__((format(printf, 1, 2)));
std::string fmt(const char *f, ...) {
  char b[512];
  va_list ap;
  va_start(ap, f);
  vsnprintf(b, sizeof b, f, ap);
  va_end(ap);
  return b;
}

/// CCV_DEC_POR_COPY_AS_PMOV=1, the stub's run mode: por pd, ps, ps decodes
/// as pmov pd, ps (O-20, OA's rev 396).
bool porCopyAsPmov() {
  static const bool v = [] {
    const char *e = std::getenv("CCV_DEC_POR_COPY_AS_PMOV");
    return e && std::string(e) == "1";
  }();
  return v;
}

/// chwidth.multi's k-th register, a predicate transfer's k-th predicate:
/// the mask's k-th set bit, ascending (0 when the mask is empty).
unsigned nthBit(uint32_t mask, unsigned k) {
  for (unsigned b = 0, n = 0; b != 32; ++b)
    if (mask >> b & 1u && n++ == k) return b;
  return 0;
}
unsigned popOr1(uint32_t m) { return m ? unsigned(__builtin_popcount(m)) : 1u; }

int64_t immAt(const Decoded &d, int8_t k) {
  return k >= 0 && size_t(k) < d.imms.size() ? d.imms[size_t(k)] : 0;
}

uint32_t chwMask(const Decoded &d) { return d.imms.empty() ? 0u : uint32_t(d.imms[0]) & 0xffffu; }
uint32_t predMask(const Decoded &d) { return d.quals.empty() ? 0u : d.quals[0] & 15u; }
/// A row's decode slots for this word (slotsOf's rules, from fields).
unsigned rowSlots(const OpInfo *op, const Decoded &d) {
  switch (op->slots) {
  case kSlotsTwo: return 2;
  case kSlotsMaskPop: return popOr1(op->chw == 2 ? chwMask(d) : predMask(d));
  case kSlotsTwoIfGuarded: return op->guard && barRelease() ? 2u : 1u;
  default: return 1;
  }
}

/// srcRegs' rules (stub.h), from the fields rather than the record's uses.
void sources(Decoded &d) {
  const OpInfo *op = d.op;
  std::vector<unsigned> g = d.gin;
  if (op->chw == 1) g.assign(1, g.empty() ? 0u : g[0]);
  else if (op->chw == 2) g.assign(1, nthBit(chwMask(d), 0));
  else if (op->ret) g.assign(1, d.imms.empty() ? 14u : unsigned(d.imms[0] >> 4) & 15u);
  else {
    // A guarded move's old destination is the merge, not a source; a
    // tied input (rd = rd_in) is.
    if (op->old_dst_use && d.gdst >= 0 && g.size() > op->nsrc && g[0] == unsigned(d.gdst))
      g.erase(g.begin());
    // Format A names rs2 (and rs1) whether the op reads it or not, and
    // CCV.json lists every field: the first nsrc are the op's sources.
    if (op->cls != kAtomic && g.size() > op->nsrc) g.resize(op->nsrc);
  }
  d.src = g;
  d.src_ok = g.size() == op->nsrc || op->cls == kAtomic;
}

}  // namespace

Decoded decodeWord(uint64_t word, unsigned len, const std::string &brk) {
  Decoded d;
  d.len = len;
  const uint64_t w = len >= 8 ? word : word & ((1ull << (8 * len)) - 1);
  const OpEnc *e = encOfWord(w);
  if (!e) {
    if (brk != "dec-no-unclaimed") d.unclaimed = unclaimedOfWord(w);
    d.why = d.unclaimed ? fmt("word %012llx matches no row, but the record %s",
                              (unsigned long long)w, d.unclaimed->rec)
                        : fmt("word %012llx matches no row", (unsigned long long)w);
    return d;
  }
  d.enc = e;
  // The record's operands, outs then ins, each with its role (EI-10 (1)).
  // A tied input names its tie's field (C_ADD's rd_in is rd).
  for (unsigned i = 0; i != e->nopnds; ++i) {
    const OpEncOpnd &o = e->opnds[i];
    unsigned width = 0;
    const uint64_t v = fieldOf(*e, o.field, w, width);
    switch (o.kind) {
    case kOpndGpr:
      if (o.out) d.gdst = int(v);
      else d.gin.push_back(unsigned(v));
      break;
    case kOpndPred:
      if (o.out) d.pdst = int(v);
      else d.quals.push_back(unsigned(v));
      break;
    case kOpndPqual:
    case kOpndPsrc:
    case kOpndPmask4: d.quals.push_back(unsigned(v)); break;
    case kOpndImm:
    case kOpndBrTarget:
    case kOpndCallTarget:
    case kOpndSrdSel:
      d.imms.push_back(o.sign && brk != "dec-no-sext" ? sext(v, width) : int64_t(v));
      break;
    }
  }
  if (brk == "dec-swap-src" && d.gin.size() >= 2) std::swap(d.gin[0], d.gin[1]);
  // The slots FET's predecode charged the word (D11 (9), FA on EI-15 (4)):
  // its matched row's, from the row and the word's own mask fields, before
  // any length or operand-range check, since FET checks neither. A word that
  // matches no row keeps 1. ill-unpadded (a control) leaves an F-ILLEGAL
  // word at 1, the leak FA's ruling closes.
  if (brk != "ill-unpadded") d.slots = rowSlots(&kOps[e->opcode - 1], d);
  if (e->bytes != len) {
    d.why = fmt("word %012llx is %s, %u bytes, but FET delivered %u", (unsigned long long)w,
                kOps[e->opcode - 1].name, e->bytes, len);
    return d;
  }
  // An operand outside its allocated values (operand_ranges, D12 (3)).
  if (brk != "dec-no-range")
    if (const OpRange *r = opRangeBad(*e, w)) {
      d.range = r;
      unsigned width = 0;
      const uint64_t v = fieldOf(*e, r->field, w, width) >> r->lo &
                         ((uint64_t(2) << (r->hi - r->lo)) - 1);
      d.why = fmt("word %012llx is %s with %s[%u:%u] = %llu, a reserved value",
                  (unsigned long long)w, kOps[e->opcode - 1].name, r->field, r->hi, r->lo,
                  (unsigned long long)v);
      return d;
    }
  d.op = &kOps[e->opcode - 1];
  if (brk == "ill-unpadded") d.slots = rowSlots(d.op, d);
  if (porCopyAsPmov() && !std::strcmp(d.op->name, "POR") && d.quals.size() >= 2 &&
      d.quals[0] == d.quals[1])
    d.op = opByName("PMOV");
  sources(d);
  return d;
}

unsigned slotsOfDecoded(const Decoded &d) { return d.slots; }

Built buildUops(const Decoded &d, const Bits &f, const Ch &c) {
  Built b;
  const OpInfo *op = d.op;
  auto err = [&](std::string s) { b.errs.push_back("dec model: " + s); };
  const uint64_t pc = get(f, c.fet_dec, "pc");
  const std::vector<unsigned> &g = d.src;
  if (!d.src_ok)
    err(fmt("%s at pc %llx: its fields give %zu sources, its row %u", op->name,
            (unsigned long long)pc, g.size(), unsigned(op->nsrc)));
  auto gs = [&](size_t i) { return i < g.size() ? g[i] : 0u; };

  Bits u = msgOf(c.dec_ooe);
  put(u, c.dec_ooe, "warp_id", get(f, c.fet_dec, "warp_id"));
  put(u, c.dec_ooe, "pc", pc);
  put(u, c.dec_ooe, "group_mask", get(f, c.fet_dec, "group_mask"));
  put(u, c.dec_ooe, "final_exit", get(f, c.fet_dec, "final_exit"));
  put(u, c.dec_ooe, "all_waiting", get(f, c.fet_dec, "all_waiting"));
  put(u, c.dec_ooe, "fetch_epoch", get(f, c.fet_dec, "fetch_epoch"));

  // The guard and the predicate destination are separate fields (Q-21).
  unsigned pguard = 0, pneg = 0;
  if (op->guard || op->pdata) {
    if (d.quals.empty()) err(fmt("%s at pc %llx has no qualifier field", op->name,
                                 (unsigned long long)pc));
    else { pguard = d.quals[0] & 3; pneg = (d.quals[0] >> 2) & 1; }
  }
  const unsigned dst = op->chw ? gs(0) : d.gdst >= 0 ? unsigned(d.gdst) : 0u;
  const unsigned pdst = d.pdst >= 0 ? unsigned(d.pdst) : 0u;
  put(u, c.dec_ooe, "uop_class", op->cls);
  const uint32_t sa = schedAttrOf(op);
  put(u, c.dec_ooe, "sched_attr", sa);
  put(u, c.dec_ooe, "src_valid", srcValidOf(op));
  put(u, c.dec_ooe, "pred_use", predUseOf(op));
  put(u, c.dec_ooe, "imm_kind", immKindOf(op));
  if (op->cls == kLoad || op->cls == kStore || op->cls == kAtomic) {
    const unsigned mop = op->pxfer ? (op->cls == kStore ? kMemPredStore : kMemPredLoad)
                                   : op->cls == kStore ? kMemStore : kMemLoad;
    put(u, c.dec_ooe, "mem_op", mop);
    put(u, c.dec_ooe, "space", op->shared ? kSpaceShared : kSpaceGlobal);
    put(u, c.dec_ooe, "ordering", 0);
  } else if (op->cls == kFence) {
    // scope [2:0], ordering [4:3]: the fence's one memop field (IS-11).
    put(u, c.dec_ooe, "mem_op", kMemFence);
    put(u, c.dec_ooe, "space", kSpaceGlobal);
    put(u, c.dec_ooe, "ordering", uint64_t(immAt(d, 0)));
  } else if (releaseFence(op)) {
    put(u, c.dec_ooe, "mem_op", kMemFence);
    put(u, c.dec_ooe, "space", kSpaceGlobal);
    put(u, c.dec_ooe, "ordering", kArriveOrdering);
  }
  put(u, c.dec_ooe, "opcode", opcodeOf(op));
  put(u, c.dec_ooe, "src_arch", (gs(0) << 4) | gs(1));
  put(u, c.dec_ooe, "src2_arch", gs(2));
  put(u, c.dec_ooe, "dst_arch", dst);

  uint32_t imm = uint32_t(op->disp_imm >= 0 ? immAt(d, op->disp_imm) : immAt(d, op->alu_imm));
  if (op->cls == kBranch) {
    imm = uint32_t(immAt(d, 0));   // halfwords from the next instruction
  } else if (collPred(op)) {
    if (d.quals.size() < 2) err(fmt("%s at pc %llx without its predicate source", op->name,
                                    (unsigned long long)pc));
    else imm = (d.quals[1] & 7) | ((d.quals[1] & 7) << 3);
  } else if (op->cls == kPredLogic) {
    if (d.quals.size() < 2) err(fmt("%s at pc %llx without two predicate sources", op->name,
                                    (unsigned long long)pc));
    else if (!std::strcmp(op->name, "PMOV")) imm = (d.quals[0] & 7) | ((d.quals[0] & 7) << 3);
    else imm = (d.quals[0] & 7) | ((d.quals[1] & 7) << 3);
  } else if (isBarrier(op)) {
    imm = uint32_t(immAt(d, 0));
  } else if (op->chw) {
    imm = uint32_t(immAt(d, op->chw == 2 ? 1 : 0)) & 3u;
  } else if (op->srd_sel >= 4) {
    imm = 0;   // the clocks: ccv-sim's literal 0 until OOE substitutes (TI-802)
  }
  put(u, c.dec_ooe, "imm", imm);
  put(u, c.dec_ooe, "ilen", d.len / 2 - 1);
  put(u, c.dec_ooe, "pred_neg", pneg);
  put(u, c.dec_ooe, "scale_en", immAt(d, op->scale_imm) != 0);
  if (op->slot_imm >= 0) {
    put(u, c.dec_ooe, "slot_form", 1);
    put(u, c.dec_ooe, "arg_slot", uint32_t(immAt(d, op->slot_imm)) & 15u);
  }
  if (op->local) put(u, c.dec_ooe, "local_form", 1);
  put(u, c.dec_ooe, "xfer_size", xferOf(op));
  put(u, c.dec_ooe, "xfer_signed", xferSigned(op));
  put(u, c.dec_ooe, "pred_guard", pguard);
  put(u, c.dec_ooe, "pred_dst", pdst);
  put(u, c.dec_ooe, "pred_we", op->pwrite && !op->pxfer);
  put(u, c.dec_ooe, "checkpoint_id", get(f, c.fet_dec, "checkpoint_id"));
  put(u, c.dec_ooe, "pred_taken", get(f, c.fet_dec, "pred_taken"));

  if (op->chw == 2) {
    // chwidth.multi: a chwidth per register of the mask, ascending; the hold
    // on the last only (AR-24 (c), OA's rev 222).
    const uint32_t m = chwMask(d);
    const unsigned n = popOr1(m);
    for (unsigned k = 0; k != n; ++k) {
      const unsigned reg = nthBit(m, k);
      Bits v = u;
      put(v, c.dec_ooe, "src_arch", reg << 4);
      put(v, c.dec_ooe, "dst_arch", reg);
      if (!m) {
        // An empty mask (D12 (13)): one sibling naming no register, the
        // converged mark (all_waiting) as every sibling's; OOE raises F-WIDTH
        // in a diverged warp, and in a converged one it changes no width.
        put(v, c.dec_ooe, "src_valid", 0);
        put(v, c.dec_ooe, "sched_attr",
            uint64_t(get(v, c.dec_ooe, "sched_attr")) & ~(1u << 10));
      }
      if (k + 1 != n)
        put(v, c.dec_ooe, "sched_attr",
            (sa & ~(7u << 3)) | (kSerNone << 3) | 1u << kAttrCommitWidthBit);
      b.uops.push_back({v, k});
    }
    return b;
  }
  if (op->cls == kAtomic) {
    // Two decode slots under one id (TI-39): the address first, rs and rd
    // second; a CAS's second carries rs_cmp, rs_swap and pd.
    Bits a1 = u, a2 = u;
    put(a1, c.dec_ooe, "src_arch", (gs(0) << 4) | gs(1));
    put(a1, c.dec_ooe, "src2_arch", 0);
    put(a1, c.dec_ooe, "src_valid", 3);
    put(a1, c.dec_ooe, "dst_arch", 0);
    put(a1, c.dec_ooe, "sched_attr", (sa & ~(1u << 10)) | 1u << kAttrPairFirstBit);
    put(a2, c.dec_ooe, "src_arch", gs(2) << 4);
    put(a2, c.dec_ooe, "src2_arch", 0);
    put(a2, c.dec_ooe, "src_valid", 1);
    put(a2, c.dec_ooe, "sched_attr", sa | 1u << kAttrPairSecondBit);
    if (isCas(op)) {
      put(a2, c.dec_ooe, "src_arch", (gs(2) << 4) | gs(3));
      put(a2, c.dec_ooe, "src_valid", 3);
      put(a1, c.dec_ooe, "sched_attr", (sa & ~(3u << 9)) | 1u << kAttrPairFirstBit);
      put(a1, c.dec_ooe, "pred_we", 0);
      put(a1, c.dec_ooe, "pred_dst", 0);
    }
    b.uops.push_back({a1, 0});
    b.uops.push_back({a2, 0});
    b.pair = true;
    return b;
  }
  if (op->pxfer) {
    // One uop per predicate of the mask, ascending, uop k at disp + 4p
    // (TI-36).
    const int64_t disp = immAt(d, op->disp_imm);
    const uint32_t m = predMask(d);
    const unsigned n = popOr1(m);
    for (unsigned k = 0; k != n; ++k) {
      const unsigned p = nthBit(m, k);
      Bits v = u;
      put(v, c.dec_ooe, "imm", uint32_t(disp + 4 * int64_t(p)));
      if (!m) {
        // An empty mask (D12 (13)): one sibling naming no predicate. ccv-sim
        // retires it moving nothing, with no access and no fault.
        put(v, c.dec_ooe, "pred_we", 0);
        put(v, c.dec_ooe, "pred_use", 0);
        put(v, c.dec_ooe, "sched_attr",
            uint64_t(get(v, c.dec_ooe, "sched_attr")) & ~(1u << 9));
      } else if (op->cls == kLoad) {
        put(v, c.dec_ooe, "pred_dst", p);
        put(v, c.dec_ooe, "pred_we", 1);
      } else {
        put(v, c.dec_ooe, "pred_guard", p);
        put(v, c.dec_ooe, "pred_neg", 0);
      }
      b.uops.push_back({v, k});
    }
    return b;
  }
  b.uops.push_back({u, 0});
  return b;
}

std::vector<std::string> checkAgainst(const Decoded &d, const Record &r) {
  std::vector<std::string> e;
  auto bad = [&](std::string s) {
    e.push_back(fmt("dec model: seq %llu at pc %llx: ", (unsigned long long)r.seq,
                    (unsigned long long)r.pc) + s);
  };
  if (!d.op) {
    // ccv-sim faulted it too: its cause is the run's (Oracle::fault).
    if (r.kind == "fault") return e;
    if (d.unclaimed)
      bad("the word decodes F-ILLEGAL (" + d.why + ") but ccv-sim ran " + r.op +
          ": ops.json has no row for an instruction the compiler emits (D12 (10))");
    else
      bad("the word decodes F-ILLEGAL (" + d.why + ") but ccv-sim ran " + r.op);
    return e;
  }
  const OpInfo *named = &kOps[d.enc->opcode - 1];
  if (r.op != named->name) bad(fmt("the word decodes to %s, ccv-sim ran %s", named->name,
                                    r.op.c_str()));
  if (r.size != d.len) bad(fmt("%u bytes, ccv-sim's %u", d.len, r.size));
  if (r.imms != d.imms) {
    std::string a, b;
    for (int64_t v : d.imms) a += fmt(" %lld", (long long)v);
    for (int64_t v : r.imms) b += fmt(" %lld", (long long)v);
    bad(fmt("%s's immediates [%s ] from the word, [%s ] in ccv-sim's record", named->name,
            a.c_str(), b.c_str()));
  }
  if (r.quals != d.quals) {
    std::string a, b;
    for (unsigned v : d.quals) a += fmt(" %u", v);
    for (unsigned v : r.quals) b += fmt(" %u", v);
    bad(fmt("%s's qualifiers [%s ] from the word, [%s ] in ccv-sim's record", named->name,
            a.c_str(), b.c_str()));
  }
  // A fault record wrote nothing; a chwidth's def is there only when a
  // widening cleared bits (AR-24 (c)); a predicate load's only when its
  // value changed (O-62).
  if (r.kind != "fault") {
    const RegVal *gd = r.gprDef(), *pd = r.predDef();
    if (gd && int(gd->idx) != d.gdst && !d.op->chw)
      bad(fmt("%s writes R%d by the word, R%u by ccv-sim", named->name, d.gdst, gd->idx));
    if (pd && !d.op->pxfer && int(pd->idx) != d.pdst)
      bad(fmt("%s writes P%d by the word, P%u by ccv-sim", named->name, d.pdst, pd->idx));
  }
  if (d.op->chw != 2 && !d.op->pxfer) {
    bool ok = true;
    const std::vector<unsigned> g = srcRegs(d.op, r, 0, ok);
    if (ok && g != d.src) {
      std::string a, b;
      for (unsigned v : d.src) a += fmt(" R%u", v);
      for (unsigned v : g) b += fmt(" R%u", v);
      bad(fmt("%s's sources [%s ] from the word, [%s ] from ccv-sim's record", d.op->name,
              a.c_str(), b.c_str()));
    }
  }
  return e;
}

}  // namespace decw
}  // namespace skel
}  // namespace ccv
