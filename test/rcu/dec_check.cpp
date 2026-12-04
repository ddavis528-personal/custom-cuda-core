//===-- dec_check.cpp - the model's decode of a release arrive --------------===//
//
// AR-505, RA 208-209, TI-719: bar.arrive's row carries `release`; with
// CCV_BAR_RELEASE on (the default) RCU classes it as a fence memop: unit Mem,
// kind Fence, no source read, no destination, no guard, so it sends one
// rcu_miu_addr message and no done, as C_FENCE does. A barrier wait stays
// out of Mem. test/rcu/run-rtl.sh runs it; --control norel decodes a copy of
// the arrive's row without `release`, which must fail the same check.
// Usage: dec_check [--control norel]
//===----------------------------------------------------------------------===//
#include <cstdio>
#include <cstring>
#include "rcu_decode.h"

using namespace ccv::skel;
namespace R = ccv::rcu;

namespace {

const OpInfo *byName(const char *n) {
  for (const OpInfo &o : kOps)
    if (!std::strcmp(o.name, n)) return &o;
  return nullptr;
}

int fails = 0;
void expect(bool ok, const char *what) {
  if (!ok) { std::printf("dec_check: %s\n", what); ++fails; }
}

}  // namespace

int main(int argc, char **argv) {
  const bool norel = argc == 3 && !std::strcmp(argv[1], "--control") && !std::strcmp(argv[2], "norel");
  if (!barRelease()) { std::printf("dec_check: run with CCV_BAR_RELEASE on (unset or 1)\n"); return 2; }
  const OpInfo *arr = byName("C_BAR_ARRIVE"), *wait = byName("C_BAR_WAIT"), *fen = byName("C_FENCE");
  if (!arr || !wait || !fen) { std::printf("dec_check: opcode rows missing\n"); return 2; }
  OpInfo a = *arr;
  if (norel) a.release = false;
  const R::OpClass c = rcudec::classOf(&a, false, false);
  const R::OpClass f = rcudec::classOf(fen, false, false);
  expect(c.unit == R::Unit::Mem, "the release arrive is not a Mem op");
  expect(c.mk == R::MemKind::Fence, "the release arrive is not a fence");
  expect(c.unit == f.unit && c.mk == f.mk && c.reads == f.reads && c.gdst == f.gdst &&
             c.guarded == f.guarded,
         "the release arrive does not decode as C_FENCE does");
  expect(c.reads == 0 && !c.gdst && !c.guarded, "the release arrive reads, writes or is guarded");
  expect(rcudec::classOf(wait, false, false).unit != R::Unit::Mem, "a barrier wait decodes as Mem");
  std::printf("dec_check%s: release arrive as a fence: %s (%d mismatches)\n",
              norel ? ", control norel" : "", fails ? "FAIL" : "PASS", fails);
  return fails ? 1 : 0;
}
