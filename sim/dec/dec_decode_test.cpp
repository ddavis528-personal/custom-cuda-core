//===-- dec_decode_test.cpp - DEC's decoder, word by word ------------------===//
//
// The decoder's claims that no oracle kernel can reach, each with a negative
// control that must fail (CLAUDE.md):
//   roles      operands by kOpEnc's roles: C_ADD's tied rd_in reads rd's
//              field; LD_GLOBAL's negative offset is sign-extended
//              (controls dec-swap-src, dec-no-sext);
//   ranges     every operand_ranges key (kOpRanges): its lowest allowed value
//              decodes, its lowest reserved value is F-ILLEGAL (D12 (3);
//              control dec-no-range);
//   unclaimed  every compiler record no row stands for (kOpUnclaimed) decodes
//              F-ILLEGAL and names that record; checkAgainst() fails it
//              against a record ccv-sim ran and not against a fault record
//              (D12 (10); control dec-no-unclaimed);
//   slots      an F-ILLEGAL word's fault-uop count is the slots FET's
//              predecode charged (D11 (9), FA on EI-15 (4)): a word that
//              matches a row and breaks its length keeps the row's slots
//              (ATOM_ADD_G 2, LD_PRED_G with mask 0111 3), and so does a
//              known opcode whose other fixed bits are wrong (CHWIDTH_MULTI
//              with regmask 1011 and a broken upper field: 3; FA rev 96,
//              EI-16); a word that matches no row otherwise 1 (control
//              ill-unpadded).
// The dec_unit bench (FA-25, IN) takes these words at DEC's ports when it
// lands; until then this links against the skeleton's objects
// (sim/dec/run-decode-test.sh).
//===----------------------------------------------------------------------===//
#include "dec_decode.h"

#include <cstdio>
#include <cstring>
#include <iterator>
#include <map>
#include <string>
#include <tuple>
#include <vector>

using namespace ccv;
using namespace ccv::skel;

namespace {

struct Result {
  bool pass = true;
  std::string why;
  void fail(const std::string &s) {
    if (pass) why = s;
    pass = false;
  }
};

/// v's bits, lowest first, into mask's set bits, lowest first.
uint64_t deposit(uint64_t mask, uint64_t v) {
  uint64_t w = 0;
  for (uint64_t m = mask; m; m &= m - 1, v >>= 1)
    if (v & 1) w |= m & -m;
  return w;
}

const OpEnc *entryOf(const char *rec) {
  for (const OpEnc &e : kOpEnc)
    if (!std::strcmp(e.rec, rec)) return &e;
  return nullptr;
}

uint64_t fieldMask(const OpEnc &e, const char *var) {
  for (unsigned i = 0; i != e.nfields; ++i)
    if (!std::strcmp(e.fields[i].var, var)) return e.fields[i].mask;
  return 0;
}

Result roles(const std::string &brk) {
  Result r;
  if (const OpEnc *e = entryOf("C_ADD")) {
    const uint64_t w = e->value | deposit(fieldMask(*e, "rd"), 3) | deposit(fieldMask(*e, "rs"), 5);
    const decw::Decoded d = decw::decodeWord(w, e->bytes, brk);
    if (!d.op) r.fail("C_ADD r3, r5 decodes F-ILLEGAL: " + d.why);
    else if (d.gdst != 3 || d.gin != std::vector<unsigned>{3, 5})
      r.fail("C_ADD r3, r5 reads its tied rd_in from rd's field and then rs: want gin {3, 5}, gdst 3");
  } else {
    r.fail("no C_ADD entry in kOpEnc");
  }
  if (const OpEnc *e = entryOf("LD_GLOBAL")) {
    const uint64_t m = fieldMask(*e, "off");
    const unsigned width = unsigned(__builtin_popcountll(m));
    const uint64_t w = e->value | deposit(fieldMask(*e, "rdata"), 1) |
                       deposit(fieldMask(*e, "rbase"), 2) |
                       deposit(m, (uint64_t(-4)) & ((uint64_t(1) << width) - 1));
    const decw::Decoded d = decw::decodeWord(w, e->bytes, brk);
    if (!d.op) r.fail("LD_GLOBAL r1, [r2-4] decodes F-ILLEGAL: " + d.why);
    else if (d.imms != std::vector<int64_t>{-4})
      r.fail("LD_GLOBAL r1, [r2-4]: its offset is signed, want imms {-4}");
  } else {
    r.fail("no LD_GLOBAL entry in kOpEnc");
  }
  return r;
}

Result ranges(const std::string &brk) {
  Result r;
  // Each key (opcode, field, slice) and its allowed intervals.
  using Key = std::tuple<unsigned, std::string, unsigned, unsigned>;
  std::map<Key, std::vector<std::pair<uint32_t, uint32_t>>> keys;
  for (const OpRange &q : kOpRanges)
    if (*q.field) keys[{q.opcode, q.field, q.hi, q.lo}].push_back({q.min, q.max});
  if (keys.empty()) r.fail("kOpRanges is empty: ops.json has no operand_ranges");
  unsigned by_range = 0;
  for (const auto &[k, iv] : keys) {
    const auto &[opcode, field, hi, lo] = k;
    const OpEnc *e = nullptr;
    for (const OpEnc &x : kOpEnc)
      if (x.opcode == opcode && fieldMask(x, field.c_str())) { e = &x; break; }
    if (!e) { r.fail("no kOpEnc entry for opcode " + std::to_string(opcode) + " field " + field); continue; }
    auto allowed = [&](uint64_t v) {
      for (const auto &[a, b] : iv) if (v >= a && v <= b) return true;
      return false;
    };
    const uint64_t top = uint64_t(1) << (hi - lo + 1);
    uint64_t bad = top;
    for (uint64_t v = 0; v != top; ++v) if (!allowed(v)) { bad = v; break; }
    const uint64_t fm = fieldMask(*e, field.c_str());
    // The word's fixed bits stand; the field is 0 outside the slice.
    auto word = [&](uint64_t v) { return (e->value & ~fm) | deposit(fm, v << lo); };
    const std::string name = std::string(e->rec) + " " + field + "[" + std::to_string(hi) + ":" +
                             std::to_string(lo) + "]";
    const decw::Decoded ok = decw::decodeWord(word(iv.front().first), e->bytes, brk);
    if (!ok.op) r.fail(name + " = " + std::to_string(iv.front().first) +
                       " is allowed but decodes F-ILLEGAL: " + ok.why);
    if (bad == top) continue;  // every value allowed: nothing to reject
    const decw::Decoded no = decw::decodeWord(word(bad), e->bytes, brk);
    if (no.op) r.fail(name + " = " + std::to_string(bad) + " is reserved but decodes to " +
                      no.op->name);
    by_range += no.range != nullptr;
  }
  if (r.pass && !by_range) r.fail("no reserved value was refused by its range");
  return r;
}

Result unclaimed(const std::string &brk) {
  Result r;
  unsigned n = 0;
  for (const OpUnclaimed &u : kOpUnclaimed) {
    if (!*u.rec || encOfWord(u.value)) continue;
    ++n;
    const decw::Decoded d = decw::decodeWord(u.value, u.bytes, brk);
    if (d.op) { r.fail(std::string(u.rec) + " decodes to " + d.op->name); continue; }
    // Records can overlap (CVT_D0_S0_R0 and its _W16_32 form): any that
    // matches the word will do.
    if (!d.unclaimed || (u.value & d.unclaimed->mask) != d.unclaimed->value) {
      r.fail(std::string(u.rec) + "'s word names no unclaimed record it matches: " + d.why);
      continue;
    }
    Record ran;
    ran.op = u.rec;
    ran.kind = "exec";
    ran.size = u.bytes;
    const std::vector<std::string> e = decw::checkAgainst(d, ran);
    if (e.size() != 1 || e[0].find("D12 (10)") == std::string::npos)
      r.fail(std::string(u.rec) + ": checkAgainst does not fail a record ccv-sim ran (D12 (10))");
    Record faulted = ran;
    faulted.kind = "fault";
    if (!decw::checkAgainst(d, faulted).empty())
      r.fail(std::string(u.rec) + ": checkAgainst fails a fault record");
  }
  if (!n) r.fail("kOpUnclaimed has no word that matches no row");
  return r;
}

Result slots(const std::string &brk) {
  Result r;
  // A 4-byte row delivered as 6 bytes: F-ILLEGAL by its length, which FET's
  // predecode does not check, so it charged the row's slots.
  auto wrongLength = [&](const char *rec, uint64_t w, unsigned want) {
    const OpEnc *e = entryOf(rec);
    if (!e) { r.fail(std::string("no ") + rec + " entry in kOpEnc"); return; }
    const decw::Decoded d = decw::decodeWord(e->value | w, e->bytes + 2, brk);
    if (d.op) r.fail(std::string(rec) + " at " + std::to_string(e->bytes + 2) + " bytes decodes");
    else if (d.slots != want)
      r.fail(std::string(rec) + " F-ILLEGAL by its length counts " + std::to_string(d.slots) +
             " slots, FET charged " + std::to_string(want));
  };
  wrongLength("ATOM_ADD_G", 0, 2);
  if (const OpEnc *e = entryOf("LD_PRED_G"))
    wrongLength("LD_PRED_G", deposit(fieldMask(*e, "rdata"), 7), 3);
  // Legal words keep their count (the crack's).
  if (const OpEnc *e = entryOf("LD_PRED_G")) {
    const decw::Decoded d = decw::decodeWord(e->value | deposit(fieldMask(*e, "rdata"), 7), e->bytes, brk);
    if (!d.op || d.slots != 3) r.fail("LD_PRED_G with mask 0111 counts " + std::to_string(d.slots) + " slots, want 3");
  }
  // A known opcode, its upper fixed field broken: F-ILLEGAL by its full
  // mask, but FET's predecode reads only the opcode and charged regmask's
  // popcount (FA rev 96, EI-16).
  if (const OpEnc *e = entryOf("CHWIDTH_MULTI")) {
    const uint64_t up = e->mask & ~uint64_t(0x7ff);
    if (!up) r.fail("CHWIDTH_MULTI fixes no bit above [10:0]: pick another row");
    else {
      const uint64_t w = (e->value ^ (up & -up)) | deposit(fieldMask(*e, "regmask"), 0xb);
      const decw::Decoded d = decw::decodeWord(w, e->bytes, brk);
      if (d.op) r.fail(std::string("CHWIDTH_MULTI with a broken upper field decodes to ") + d.op->name);
      else if (d.slots != 3)
        r.fail("CHWIDTH_MULTI with a broken upper field and regmask 1011 counts " +
               std::to_string(d.slots) + " slots, FET's predecode charged 3");
    }
  } else {
    r.fail("no CHWIDTH_MULTI entry in kOpEnc");
  }
  // A word that matches no row: 1.
  unsigned n = 0;
  for (const OpUnclaimed &u : kOpUnclaimed) {
    if (!*u.rec || encOfWord(u.value)) continue;
    ++n;
    const decw::Decoded d = decw::decodeWord(u.value, u.bytes, brk);
    if (!d.op && !predecodeOfWord(u.value) && d.slots != 1)
      r.fail(std::string(u.rec) + " has no known opcode but counts " + std::to_string(d.slots));
  }
  if (!n) r.fail("no word that matches no row to try");
  return r;
}

struct Test {
  const char *name;
  Result (*fn)(const std::string &);
  std::vector<std::string> controls;
};

}  // namespace

int main(int argc, char **argv) {
  const std::vector<Test> tests = {
      {"roles", roles, {"dec-swap-src", "dec-no-sext"}},
      {"ranges", ranges, {"dec-no-range"}},
      {"unclaimed", unclaimed, {"dec-no-unclaimed"}},
      {"slots", slots, {"ill-unpadded"}},
  };
  const std::string only = argc > 1 ? argv[1] : "";
  unsigned bad = 0, n = 0, nc = 0;
  for (const Test &t : tests) {
    if (!only.empty() && only != t.name) continue;
    ++n;
    nc += t.controls.size();
    const Result r = t.fn("");
    std::printf("%-14s %s%s%s\n", t.name, r.pass ? "PASS" : "FAIL", r.pass ? "" : ": ",
                r.why.c_str());
    bad += !r.pass;
    for (const std::string &c : t.controls) {
      const Result rc = t.fn(c);
      std::printf("  control %-16s %s%s%s\n", c.c_str(), rc.pass ? "PASSED (must fail)" : "fails",
                  rc.pass ? "" : ": ", rc.why.c_str());
      bad += rc.pass;
    }
  }
  // run-tests.sh reads this line: the counts, then the verdict.
  std::printf("dec-decode-test: %u tests, %u controls, %s\n", n, nc,
              bad ? "FAILED" : "all pass, every control fails");
  return bad ? 1 : 0;
}
