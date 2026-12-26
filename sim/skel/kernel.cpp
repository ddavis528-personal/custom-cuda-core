//===-- kernel.cpp - S1 functional stubs ---------------------------------===//
//
// One stub per block type. Each reads only its own receivers and writes only
// its own senders, pops every message the cycle it lands (so the bank's
// bounded-response check measures the stub, not a backlog), and checks what
// arrived against the oracle record wherever the record says what it should
// be. Nothing here uses a message's trace identity to decide what to DO --
// only to find the record a check compares against. The two exceptions are
// named where they happen: fetch order and decode (strategy §1's "what"), and
// a lane's ALU result.
//===----------------------------------------------------------------------===//
#include "stub.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <fstream>
#include <list>
#include <set>
#include <sstream>
#include <tuple>
#include <unordered_map>

namespace ccv {
namespace skel {

void Kernel::fail(const char *fmt, ...) {
  // Every failure prints, up to a bound against a runaway: the controls in
  // tools/check-kernel.sh grep for one instruction's line, and with an
  // out-of-order OOE (sim/ooe/) which instruction fails first is a matter
  // of issue order, not of which check fired.
  // Past a grouping-dependent stop (TI-881 (d)) nothing more is judged.
  if (group_stop) { ++moot_failures; return; }
  if (failures < 10000) {
    va_list ap;
    va_start(ap, fmt);
    std::fprintf(stderr, "CHECK ");
    std::vfprintf(stderr, fmt, ap);
    std::fputc('\n', stderr);
    va_end(ap);
  }
  ++failures;
}

// -- per-lane identity (TI-881; FET F15 (19)-(20)) ---------------------------

Kernel::LaneCursor &Kernel::laneCursor(unsigned orc) {
  LaneCursor &c = lane_cur[orc];
  if (c.built || orc >= orcs.size()) return c;
  c.built = true;
  const auto &recs = orcs[orc].recs;
  for (uint32_t i = 0; i != recs.size(); ++i) {
    for (unsigned l = 0; l != kLanes; ++l)
      if (recs[i].mask >> l & 1u) c.recs[l].push_back(i);
    for (const RegVal &d : recs[i].defs) c.defs[{d.pred, d.idx}].push_back(i);
  }
  return c;
}

void Kernel::laneLaunch(unsigned orc) {
  LaneCursor &c = laneCursor(orc);
  c.pos.fill(0);
  c.whole_next = 0;
  c.departed = false;
}

void Kernel::laneRestore(uint32_t seq) {
  if (const LaneUop *u = laneUop(seq)) laneCursor(u->orc).pos = u->pos;
}

bool Kernel::laneFaultFetched(unsigned orc) {
  if (orc >= orcs.size() || orcs[orc].recs.empty() || orcs[orc].recs.back().kind != "fault") return false;
  const LaneCursor &c = laneCursor(orc);
  const Record &f = orcs[orc].recs.back();
  for (unsigned l = 0; l != kLanes; ++l)
    if (f.mask >> l & 1u && c.pos[l] < c.recs[l].size()) return false;
  return true;
}

void Kernel::laneRedirect(uint32_t seq) {
  const LaneUop *u = laneUop(seq);
  if (!u) return;
  // The warp's next uop FET fetched after it, if any: its cursors are the
  // ones after the redirecting uop.
  for (size_t i = seqIndex(seq) - kLaneSeqBase + 1; i < lane_uops.size(); ++i)
    if (lane_uops[i].orc == u->orc) {
      laneCursor(u->orc).pos = lane_uops[i].pos;
      return;
    }
}

uint32_t Kernel::laneValue(unsigned orc, unsigned l, bool pred, unsigned idx, uint32_t at) {
  LaneCursor &c = laneCursor(orc);
  const auto &recs = orcs[orc].recs;
  auto bit = [&](const RegVal &v) { return pred ? (v.p >> l & 1u) : v.v[l]; };
  // The last record before `at` that wrote it, any lane's: an inactive
  // lane's value there is the lane's own, unchanged since its last record.
  auto d = c.defs.find({pred, idx});
  uint32_t first_def = uint32_t(recs.size());
  if (d != c.defs.end() && !d->second.empty()) {
    first_def = d->second.front();
    auto it = std::lower_bound(d->second.begin(), d->second.end(), at);
    if (it != d->second.begin())
      for (const RegVal &v : recs[*std::prev(it)].defs)
        if (v.pred == pred && v.idx == idx) return bit(v);
  }
  // Never written before it: the value it began with, from a read before
  // any write.
  for (uint32_t i = 0; i <= first_def && i < recs.size(); ++i)
    for (const RegVal &v : recs[i].uses)
      if (v.pred == pred && v.idx == idx) return bit(v);
  return 0;
}

uint64_t Kernel::laneIdentify(unsigned orc, uint64_t pc, uint32_t mask) {
  if (orc >= orcs.size()) return 0;
  LaneCursor &c = laneCursor(orc);
  const auto &recs = orcs[orc].recs;
  LaneUopId u;
  u.orc = orc;
  u.mask = mask;
  u.pos = c.pos;
  u.ridx.fill(-1);
  int prim = -1;
  std::set<uint32_t> distinct;
  for (unsigned l = 0; l != kLanes; ++l) {
    if (!(mask >> l & 1u)) continue;
    if (c.pos[l] >= c.recs[l].size()) {
      fail("fet: warp %u fetched %llx for lanes %08x; lane %u is past its last record", orc,
           (unsigned long long)pc, mask, l);
      continue;
    }
    const uint32_t ri = c.recs[l][c.pos[l]++];
    const Record &r = recs[ri];
    if (r.pc != pc) {
      fail("fet: warp %u fetched %llx for lanes %08x; lane %u's next record, ccv-sim's seq %llu, "
           "is %s at %llx for %08x (FI-15: FET's pick order is not ccv-sim's)",
           orc, (unsigned long long)pc, mask, l, (unsigned long long)r.seq, r.op.c_str(),
           (unsigned long long)r.pc, r.mask);
      continue;
    }
    u.ridx[l] = int32_t(ri);
    distinct.insert(ri);
    if (prim < 0) prim = int32_t(ri);
  }
  if (prim < 0) return 0;
  // An identity is kLaneSeqBase plus the uop's place in fetch order, under
  // kSeqWarpLsb bits: past that it would read as another warp's.
  if (lane_uops.size() >= (1u << kSeqWarpLsb) - kLaneSeqBase) {
    fail("fet: %zu uops named; a lane uop's identity holds %u (task 64)", lane_uops.size(),
         (1u << kSeqWarpLsb) - kLaneSeqBase);
    return 0;
  }
  const Record &p = recs[uint32_t(prim)];
  // (b): every lane's record at this PC holds the same word, so any one
  // decodes the uop. fet-merge-word, the control: the uop's highest lane's
  // record is held to it with one byte flipped, as a merged uop's lanes at
  // another word would be (no kernel at the pin merges).
  const uint32_t hi = uint32_t(u.ridx[31 - __builtin_clz(mask)]);
  for (uint32_t ri : distinct) {
    std::vector<uint8_t> b = recs[ri].bytes;
    if (brk == "fet-merge-word" && ri == hi && !b.empty()) b[0] ^= 1;
    if (b != p.bytes || recs[ri].size != p.size || recs[ri].op != p.op)
      fail("fet: warp %u's uop at %llx for lanes %08x decodes from seq %llu (%s), but lanes of it "
           "are at seq %llu, whose word differs (TI-881 (b))",
           orc, (unsigned long long)pc, mask, (unsigned long long)p.seq, p.op.c_str(),
           (unsigned long long)recs[ri].seq);
    u.sim_mask |= recs[ri].mask;
  }
  if (distinct.size() > 1) hit("fet_merge");
  u.differs = distinct.size() > 1 || p.mask != mask;
  if (u.differs || uint32_t(prim) != c.whole_next) c.departed = true;
  else c.whole_next = uint32_t(prim) + 1;
  // (c): the uop's record, each lane's from its own record. A lane off the
  // mask keeps what its own run holds before its next record.
  Record built = p;
  Record &x = built;
  x.mask = mask;
  x.taken = 0;
  x.mem.clear();
  x.stalls_before.clear();
  bool have_target = false;
  for (unsigned l = 0; l != kLanes; ++l) {
    if (u.ridx[l] < 0) continue;
    const Record &r = recs[uint32_t(u.ridx[l])];
    if (r.taken >> l & 1u) {
      if (have_target && r.target != x.target)
        fail("fet: warp %u's uop at %llx for lanes %08x: its lanes' records go to %llx and %llx",
             orc, (unsigned long long)pc, mask, (unsigned long long)x.target,
             (unsigned long long)r.target);
      x.target = r.target;
      have_target = true;
    }
    x.taken |= r.taken & (1u << l);
    for (const MemAcc &a : r.mem)
      if (a.lane == l && !p.predXfer()) x.mem.push_back(a);
  }
  // A predicate transfer's accesses are its words, at lane 0's address
  // whether lane 0 is in the group or not (O-62, TI-36): the record's own.
  if (p.predXfer()) x.mem = p.mem;
  // xlane-ordered-corrupt, the control (FA rev 196): the first read a
  // barrier orders after another lane's write expects another value, so
  // what the lane loads differs where FET's order cannot explain it.
  if (brk == "xlane-ordered-corrupt" && !xlane_corrupted)
    for (MemAcc &a : x.mem) {
      if (a.write || u.ridx[a.lane] < 0 || xlane_corrupted) continue;
      for (uint32_t i = 0; i != recs.size() && !xlane_corrupted; ++i)
        for (const MemAcc &w : recs[i].mem)
          if (w.write && w.lane != a.lane && w.shared == a.shared && w.addr < a.addr + 4 &&
              a.addr < w.addr + w.bytes && xlaneOrder(orc, w.lane, i, a.lane, uint32_t(u.ridx[a.lane])) == 1) {
            a.val ^= 1u;
            xlane_corrupted = true;
            std::fprintf(stderr, "XLANE seq %llu lane %u reads %llx, which lane %u wrote at seq %llu before a barrier "
                         "(FET's order %s ccv-sim's)\n",
                         (unsigned long long)p.seq, a.lane, (unsigned long long)a.addr, w.lane,
                         (unsigned long long)recs[i].seq, c.departed ? "has left" : "still follows");
            break;
          }
    }
  auto lanes = [&](std::vector<RegVal> &vals, bool defs) {
    for (RegVal &v : vals)
      for (unsigned l = 0; l != kLanes; ++l) {
        const RegVal *own = nullptr;
        if (u.ridx[l] >= 0) {
          const Record &r = recs[uint32_t(u.ridx[l])];
          for (const RegVal &o : defs ? r.defs : r.uses)
            if (o.pred == v.pred && o.idx == v.idx) { own = &o; break; }
        }
        uint32_t val;
        if (own) val = v.pred ? (own->p >> l & 1u) : own->v[l];
        else
          val = laneValue(orc, l, v.pred, v.idx,
                          u.pos[l] < c.recs[l].size() ? c.recs[l][u.pos[l]] : uint32_t(recs.size()));
        if (v.pred) v.p = (v.p & ~(1u << l)) | (val & 1u) << l;
        else v.v[l] = val;
      }
  };
  lanes(x.uses, false);
  lanes(x.defs, true);
  // Where the built record is ccv-sim's own, the uop names that instead of
  // holding a copy of it.
  auto same_vals = [](const std::vector<RegVal> &a, const std::vector<RegVal> &b) {
    if (a.size() != b.size()) return false;
    for (size_t i = 0; i != a.size(); ++i)
      if (a[i].pred != b[i].pred || a[i].idx != b[i].idx || a[i].v != b[i].v || a[i].p != b[i].p) return false;
    return true;
  };
  auto same_mem = [](const std::vector<MemAcc> &a, const std::vector<MemAcc> &b) {
    if (a.size() != b.size()) return false;
    for (size_t i = 0; i != a.size(); ++i)
      if (a[i].lane != b[i].lane || a[i].shared != b[i].shared || a[i].write != b[i].write ||
          a[i].addr != b[i].addr || a[i].bytes != b[i].bytes || a[i].val != b[i].val)
        return false;
    return true;
  };
  const bool alias = x.mask == p.mask && x.taken == p.taken &&
                     x.target == p.target && p.stalls_before.empty() && same_mem(x.mem, p.mem) &&
                     same_vals(x.uses, p.uses) && same_vals(x.defs, p.defs);
  if (alias) hit("lane_uop_alias");
  std::unique_ptr<Record> own = alias ? nullptr : std::make_unique<Record>(std::move(built));
  const Record &rec = alias ? p : *own;
  lane_uops.emplace_back(u, std::move(own), rec);
  return instrUid(warpSeq(orc, kLaneSeqBase + uint32_t(lane_uops.size() - 1)));
}

bool Kernel::groupDependent(uint64_t tid, const char *what) {
  if (brk == "fet-group-blind") return false;   // the control: the grouping unseen
  const LaneUop *u = uidClass(tid) == IdClass::kInstr ? laneUop(uidSeq(tid)) : nullptr;
  if (!u || !u->differs) return false;
  if (!group_stop) {
    group_stop = true;
    char buf[256];
    std::snprintf(buf, sizeof buf, "FETGROUP warp=%u pc=%llx fet_mask=%08x sim_mask=%08x seq=%llu op=%s what=%s",
                  u->orc, (unsigned long long)u->rec.pc, u->mask, u->sim_mask,
                  (unsigned long long)u->rec.seq, u->rec.op.c_str(), what);
    group_stop_line = buf;
    std::fprintf(stderr, "%s\n", buf);
    hit("fet_group_dependent");
  }
  return true;
}

bool Kernel::groupDependentAt(unsigned orc, uint64_t pc, const char *what) {
  for (size_t i = lane_uops.size(); i-- != 0;) {
    const LaneUop &u = lane_uops[i];
    if (u.orc != orc || u.rec.pc != pc) continue;
    const OpInfo *op = opByName(u.rec.op);
    if (!op || !op->chw) return false;
    return groupDependent(instrUid(warpSeq(orc, kLaneSeqBase + uint32_t(i))), what);
  }
  return false;
}

int Kernel::xlaneOrder(unsigned orc, unsigned j, uint32_t wi, unsigned l, uint32_t ri) {
  // Barriers order lanes of a warp by phase (FA rev 196, TI-881 (d)). A
  // record names its barrier in imms[0], so phases are counted per barrier
  // id. bar.sync is two records, C_BAR_ARRIVE then C_BAR_WAIT; a wait with
  // no arrival of its own pending (BAR_WAIT_PHASE, or a lone wait) arrives
  // too. Lane x's k-th arrival on id is its part in phase k, and its k-th
  // wait completes phase k, which no lane leaves before every lane arrived.
  LaneCursor &c = laneCursor(orc);
  const auto &recs = orcs[orc].recs;
  // Lane x's arrivals and completed waits on each id before record `at`.
  auto count = [&](unsigned x, uint32_t at) {
    std::map<int64_t, std::pair<uint32_t, uint32_t>> n;   // id -> (arrivals, waits)
    for (uint32_t i : c.recs[x]) {
      if (i >= at) break;
      const Record &r = recs[i];
      const bool arrive = r.op == "C_BAR_ARRIVE";
      const bool wait = r.op == "C_BAR_WAIT" || r.op == "BAR_WAIT_PHASE";
      if (!arrive && !wait) continue;
      auto &p = n[r.imms.empty() ? 0 : r.imms[0]];
      if (arrive || p.first <= p.second) ++p.first;
      if (wait) ++p.second;
    }
    return n;
  };
  const uint32_t end = uint32_t(recs.size());
  const auto wj = count(j, wi), rl = count(l, ri), tj = count(j, end), tl = count(l, end);
  auto get = [](const std::map<int64_t, std::pair<uint32_t, uint32_t>> &m, int64_t id) {
    auto it = m.find(id);
    return it == m.end() ? std::make_pair(0u, 0u) : it->second;
  };
  std::set<int64_t> ids;
  for (const auto &x : wj) ids.insert(x.first);
  for (const auto &x : rl) ids.insert(x.first);
  for (int64_t id : ids) {
    // W before R: lane j's next arrival after W is phase aw + 1, and lane l
    // has completed that phase's wait before R.
    const uint32_t aw = get(wj, id).first, wr = get(rl, id).second;
    if (wr >= aw + 1 && get(tj, id).first >= aw + 1) return 1;
    // R before W: lane l's next arrival after R is phase ar + 1, and lane j
    // has completed it before W.
    const uint32_t ar = get(rl, id).first, ww = get(wj, id).second;
    if (ww >= ar + 1 && get(tl, id).first >= ar + 1) return -1;
  }
  return 0;
}

bool Kernel::crossLaneRead(uint64_t tid, unsigned lane, uint64_t addr) {
  if (brk == "fet-group-blind") return false;
  const LaneUop *u = uidClass(tid) == IdClass::kInstr ? laneUop(uidSeq(tid)) : nullptr;
  if (!u || u->ridx[lane] < 0 || !laneCursor(u->orc).departed) return false;
  // The read's own access, for its space.
  bool shared = false;
  for (const MemAcc &a : u->rec.mem)
    if (a.lane == lane && !a.write && a.addr == addr) shared = a.shared;
  // Another lane's write to it that no barrier orders against the read
  // (FA rev 196): FET's order decides the value. A barrier-ordered one does
  // not, and a difference there is a failure.
  bool unordered = false;
  const auto &recs = orcs[u->orc].recs;
  for (uint32_t i = 0; i != recs.size() && !unordered; ++i)
    for (const MemAcc &a : recs[i].mem)
      if (a.write && a.lane != lane && a.shared == shared && a.addr < addr + 4 && addr < a.addr + a.bytes &&
          xlaneOrder(u->orc, a.lane, i, lane, uint32_t(u->ridx[lane])) == 0) {
        unordered = true;
        break;
      }
  if (!unordered) return false;
  if (!group_stop) {
    group_stop = true;
    char buf[256];
    std::snprintf(buf, sizeof buf, "FETGROUP warp=%u pc=%llx fet_mask=%08x sim_mask=%08x seq=%llu op=%s "
                  "what=lane %u's read of %llx, which another lane writes",
                  u->orc, (unsigned long long)u->rec.pc, u->mask,
                  orcs[u->orc].recs[uint32_t(std::max(u->ridx[lane], 0))].mask,
                  (unsigned long long)u->rec.seq, u->rec.op.c_str(), lane, (unsigned long long)addr);
    group_stop_line = buf;
    std::fprintf(stderr, "%s\n", buf);
    hit("fet_group_dependent");
  }
  return true;
}

bool Kernel::groupHeld(const std::string &where, uint64_t tid, const char *what) {
  if (brk == "fet-group-blind") return false;
  const LaneUop *u = uidClass(tid) == IdClass::kInstr ? laneUop(uidSeq(tid)) : nullptr;
  if (!u || !u->differs) return false;
  group_held.try_emplace({where, tid}, GroupHeld{what, failures});
  return true;
}

bool Kernel::lastUop(uint64_t tid) {
  // A wrong-path uop (FI-7 (1), TI-860) is squashed at its redirect and
  // never retires; both OOEs call this at retirement, so it is named here.
  if (uidClass(tid) == IdClass::kWrong) {
    fail("retire: wrong-path uop %016llx retired; only its redirect's squash may end it (TI-860)",
         (unsigned long long)tid);
    return false;
  }
  const Record *r = bySeq(uidSeq(tid));
  // An atomic's pair shares one id (TI-39): it retires once, as one uop.
  return !r || r->atomic() || uidSub(tid) + 1u >= r->uops();
}

void Kernel::failHeld(const std::string &where, uint64_t tid, const char *fmt, ...) {
  char buf[512];
  va_list ap;
  va_start(ap, fmt);
  std::vsnprintf(buf, sizeof buf, fmt, ap);
  va_end(ap);
  held[{where, tid}].push_back(buf);
}

void Kernel::executing(const std::string &where, uint64_t tid) {
  if (!executed.insert({where, tid}).second) {
    held.erase({where, tid});      // a replay: the earlier execution is moot
    group_held.erase({where, tid});
    if (reexecuted.insert(tid).second) hit("reexec");
  }
}

void Kernel::flushHeld() {
  // A grouping-dependent result whose last execution stands (TI-881 (d)):
  // the run stopped there. What failed after it is moot, held or not.
  if (!group_held.empty() && !group_stop) {
    auto first = group_held.begin();
    for (auto it = group_held.begin(); it != group_held.end(); ++it)
      if (it->second.failures < first->second.failures) first = it;
    const uint64_t at = first->second.failures;
    groupDependent(first->first.second, first->second.what.c_str());
    moot_failures += failures - at;
    failures = at;
    held.clear();
  }
  group_held.clear();
  // A check held for a replay that a demotion's squash made moot: the
  // instruction is past its warp's retirement boundary, so it re-executes
  // from the resume PC after a restore, not here (TI-24). Dropped, and only
  // for a parked warp past the instructions it retired.
  std::map<unsigned, uint32_t> nret;
  for (uint64_t s : retire_order) ++nret[seqWarp(uint32_t(s))];
  // A per-lane identity (TI-881) is past what its warp retired when it has
  // not retired: identities count in fetch order, not by record.
  std::set<uint32_t> lane_ret;
  // Each lane's records its warp retired, under whichever identity: a uop a
  // demotion or redirect squashed is fetched again under a new identity
  // (laneIdentify), so its replay never meets the check held under the old.
  std::set<std::tuple<unsigned, int32_t, unsigned>> lane_rec_ret;
  for (uint64_t s : retire_order)
    if (const LaneUop *u = laneUop(uint32_t(s))) {
      lane_ret.insert(uint32_t(s));
      for (unsigned l = 0; l != kLanes; ++l)
        if (u->ridx[l] >= 0) lane_rec_ret.insert({u->orc, u->ridx[l], l});
    }
  for (const auto &h : held) {
    const uint32_t seq0 = uidSeq(h.first.second);
    // An unretired uop whose every lane retired its record under a later
    // identity: squashed and run again, so the earlier execution is moot,
    // as executing() makes a replay under one identity.
    if (const LaneUop *u = laneUop(seq0); u && !lane_ret.count(seq0)) {
      bool rerun = true;
      for (unsigned l = 0; l != kLanes && rerun; ++l)
        if (u->ridx[l] >= 0 && !lane_rec_ret.count({u->orc, u->ridx[l], l})) rerun = false;
      if (rerun) continue;
    }
    const uint32_t seq = laneUop(seq0) ? warpSeq(seqWarp(seq0), lane_ret.count(seq0) ? 0u : ~0u) : seq0;
    if (parkedNow(seqWarp(seq)) && seqIndex(seq) >= nret[seqWarp(seq)]) continue;
    // Likewise for a run cut at its cycle cap (cut_short): an unretired
    // instruction's replay may simply not have come yet.
    if (cut_short && seqIndex(seq) >= nret[seqWarp(seq)]) continue;
    // Likewise for a warp the machine check killed (AR 370): an instruction
    // past what it retired never retires, and its operands (a load's data
    // the kill dropped) are moot.
    // Likewise a host kill's warp (WI-32), which has no fault record.
    if (cutShort(seqWarp(seq)) && seqIndex(seq) >= nret[seqWarp(seq)]) continue;
    for (const std::string &m : h.second) fail("%s", m.c_str());
  }
  held.clear();
}

void Kernel::bindCtx(unsigned hw, uint32_t ctaid, uint32_t wic) {
  if (brk == "orc-by-hw") return;   // the control: every context its own oracle
  // The oracle that ran (ctaid, warp_in_cta): context hw's own index first,
  // so the stub's identity holds wherever the runs name a pair twice, then
  // one no other context holds.
  auto bound = [&](unsigned o) {
    for (const auto &b : ctx_orc_)
      if (b.second == o && b.first != hw) return true;
    return false;
  };
  int pick = -1;
  if (hw < orcs.size() && orcs[hw].ctaid == ctaid && orcs[hw].warp_in_cta == wic) pick = int(hw);
  for (unsigned o = 0; pick < 0 && o != orcs.size(); ++o)
    if (orcs[o].ctaid == ctaid && orcs[o].warp_in_cta == wic && !bound(o)) pick = int(o);
  if (pick < 0) {
    fail("host: context %u allocated for ctaid %u warp_in_cta %u, which no oracle ran", hw, ctaid, wic);
    ctx_orc_.erase(hw);
    unbound_said_.insert(hw);   // said here; its uses fall back to hw
    return;
  }
  // A new lifetime in the context (WI rev 33, provswap under the RAU model):
  // its committed maps start at the zero registers again, made afresh by
  // ratOf/pratOf at their first use, not the last occupant's.
  // A restore of the same warp into the context it left keeps them: the
  // context's last oracle is kept across the free (ctx_last_).
  auto prev = ctx_last_.find(hw);
  if (prev != ctx_last_.end() && prev->second != unsigned(pick)) {
    if (hw < rat.size()) rat[hw].clear();
    if (hw < prat.size()) prat[hw].clear();
  }
  ctx_last_[hw] = unsigned(pick);
  ctx_orc_[hw] = unsigned(pick);
  orc_ctx_[unsigned(pick)] = hw;
  unbound_said_.erase(hw);
}

void Kernel::unbindCtx(unsigned hw) {
  if (brk == "orc-by-hw") return;
  ctx_orc_.erase(hw);
}

unsigned Kernel::orcIdx(unsigned hw) {
  if (brk == "orc-by-hw") return hw;
  auto b = ctx_orc_.find(hw);
  if (b != ctx_orc_.end()) return b->second;
  if (unbound_said_.insert(hw).second)
    fail("host: context %u's oracle asked while no launch binds it (WI-26)", hw);
  return hw < orcs.size() ? hw : 0;
}

void Kernel::snapshotFinal(unsigned hw) {
  // Read through context hw's maps, kept for the oracle it runs.
  const unsigned w = hw;
  Final &f = finals[orcIdx(hw)];
  const std::vector<unsigned> &r = ratOf(w);
  for (unsigned a = 0; a != kArchGprs; ++a)
    for (unsigned l = 0; l != kLanes; ++l) f.gpr[a][l] = gprAt(r[a], l);
  std::vector<unsigned> pmap = w < prat.size() ? prat[w] : std::vector<unsigned>();
  if (pmap.empty())
    for (unsigned p = 0; p != kArchPreds; ++p) pmap.push_back(physPred(w, p));
  if (brk == "swap-prat0" && w == 0) std::swap(pmap[0], pmap[1]);   // the control, here too
  for (unsigned p = 0; p != kArchPreds; ++p) f.pred[p] = predAt(pmap[p]);
}

void Kernel::checkParked(unsigned w) {
  if (w >= orcs.size()) return;
  const Parked &pk = parked[w];
  const Oracle &o = orcs[w];
  uint32_t n = 0;
  for (uint64_t s : retire_order) n += seqWarp(uint32_t(s)) == w;
  std::array<std::array<uint32_t, kLanes>, kArchGprs> want{};
  std::array<uint32_t, kArchPreds> pwant{};
  for (uint32_t i = 0; i != n && i < o.recs.size(); ++i)
    for (const RegVal &d : o.recs[i].defs) {
      if (d.pred) pwant[d.idx & 3] = d.p;
      else if (d.idx < kArchGprs) want[d.idx] = d.v;
    }
  // A held warp's lanes step back to its retired wait, which is un-retired
  // and runs again; a held drain's resume_pc names that wait, the arch PC
  // after the step-back (OA rev 619, OI-321 (b); before it, TI-40's +1 for a
  // resume_pc past the wait). So it is ccv-sim's next after the n retired,
  // held or not, and the old past-the-wait PC fails here.
  const uint64_t pc = n < o.recs.size() ? o.recs[n].pc : 0;
  if (pk.resume_pc != pc)
    fail("parked warp %u resumes at %llx; ccv-sim's next after %u retired is %llx", w,
         (unsigned long long)pk.resume_pc, n, (unsigned long long)pc);
  // A held beat's lanes step back to the wait (TI-40): the PCs PCA holds for
  // them are the wait's, or the restored warp runs past its barrier
  // (fet-ignore-held), which ccv-sim's values catch only when the other
  // warps' stores happen to land late.
  for (unsigned l = 0; l != kLanes; ++l)
    if (pk.held_lanes >> l & 1u && pk.lane_pc[l] != pk.held_pc)
      fail("parked warp %u lane %u resumes at %llx, past the wait at %llx its held beat named", w, l,
           (unsigned long long)pk.lane_pc[l], (unsigned long long)pk.held_pc);
  // Each register compared within the width ccv-sim gives it after the n
  // retired (O-38; OI-200, OA 469): above a narrow element the row is zero,
  // while ccv-sim keeps the bits the slice last held. The width is ccv-sim's,
  // never the one OOE's map reports, so a wrong width cannot hide a value.
  // parked-full-width: every register at 32 bits, as before.
  const uint32_t widths = n < o.recs.size() ? o.recs[n].widths
                          : o.recs.empty()  ? 0u
                                            : o.recs.back().widths;
  unsigned bad = 0;
  for (unsigned a = 0; a != kArchGprs; ++a) {
    auto row = pk.rows.find(a);   // one row per register, Ra as row a (TI-25 (1))
    const uint32_t em =
        brk == "parked-full-width" ? ~0u : elemMask(widths >> (2 * a) & 3u);
    for (unsigned l = 0; l != kLanes; ++l) {
      const uint32_t got = row == pk.rows.end() ? 0xbad0bad0u : row->second[l];
      if ((got & em) != (want[a][l] & em) && bad++ < 4)
        fail("parked warp %u R%u lane %u: PCA %08x, ccv-sim %08x", w, a, l, got, want[a][l]);
    }
  }
  auto prow = pk.rows.find(kArchGprs);
  for (unsigned p = 0; p != kArchPreds; ++p) {
    const uint32_t got = prow == pk.rows.end() ? 0xbad0bad0u : prow->second[p];
    if (got != pwant[p]) fail("parked warp %u P%u: PCA %08x, ccv-sim %08x", w, p, got, pwant[p]);
  }
  // Each lane's PC: the next instruction ccv-sim ran for it, held once
  // OOE's rewind beats have set them all (TI-24 (3)).
  if (pk.rewound)
    for (unsigned l = 0; l != kLanes; ++l) {
      uint64_t want_pc = o.recs.empty() ? 0 : o.recs.back().pc;
      for (size_t i = n; i < o.recs.size(); ++i)
        if (o.recs[i].mask >> l & 1u) { want_pc = o.recs[i].pc; break; }
      if (pk.lane_pc[l] != want_pc && bad++ < 8)
        fail("parked warp %u lane %u resumes at %llx; ccv-sim %llx", w, l,
             (unsigned long long)pk.lane_pc[l], (unsigned long long)want_pc);
    }
}

namespace {

// The testbench link: the flattened TL-C bundle CCV_L_W_TL_OUT / _IN were
// sized from -- A + C + E out, B + D in, each channel's fields at the stated
// parameters (512-bit beat, 48-bit address, CCV_L_W_TL_SOURCE-bit source, which
// is MLC's req_id width (AR 422), 4-bit sink), then a
// valid bit per TL channel at the top. A 128-byte line is therefore a
// TWO-BEAT burst, and EXB is where the sequencer lives. Flattened versus
// decomposed is still the EXB session's decision (tilelink_tlc).
enum : unsigned { kTlPutFull = 0, kTlGet = 4, kTlAck = 0, kTlAckData = 1 };
constexpr uint32_t kBeat = 64;                    // bytes per beat
constexpr uint32_t kBeats = kLine / kBeat;        // beats per line
constexpr uint32_t kTlSizeLine = 7;               // log2(128)
// A channel, at the bottom of tl_out
constexpr uint32_t kTlSrcW = ccv::prelim::kWTlSource;    // 8 (AR 422)
constexpr uint32_t kTlA = 635 + kTlSrcW, kTlC = 571 + kTlSrcW, kTlB = kTlA,
                   kTlD = 527 + kTlSrcW;                   // channel widths
constexpr uint32_t kAOp = 0, kAParam = 3, kASize = 6, kASrc = 10, kAAddr = kASrc + kTlSrcW,
                   kAMask = kAAddr + 48, kAData = kAMask + 64;
constexpr uint32_t kAValid = kTlA + kTlC + 4;     // a_valid, c_valid, e_valid
// D channel, above B in tl_in
constexpr uint32_t kDOp = kTlB, kDSize = kDOp + 5, kDSrc = kDSize + 4, kDSink = kDSrc + kTlSrcW,
                   kDData = kDSink + 4 + 1;
constexpr uint32_t kDValid = kTlB + kTlD + 1;     // b_valid, then d_valid
static_assert(kAValid + 3 == ccv::prelim::kWTlOut, "tl_out layout != CCV_L_W_TL_OUT");
static_assert(kDValid + 1 == ccv::prelim::kWTlIn, "tl_in layout != CCV_L_W_TL_IN");

void putBeat(Bits &b, uint32_t lsb, const Line &l, unsigned beat) {
  for (unsigned k = 0; k != kBeat; ++k) b.set(lsb + 8 * k, 8, l[beat * kBeat + k]);
}
void getBeat(const Bits &b, uint32_t lsb, Line &l, unsigned beat) {
  for (unsigned k = 0; k != kBeat; ++k)
    l[beat * kBeat + k] = uint8_t(b.get(lsb + 8 * k, 8));
}



// ---- testbench memory: the far end of EXTERNAL ---------------------------------

class Testbench : public Stub {
public:
  Testbench(int inst, Kernel &k) : Stub(inst, k) {
    // The placeholder DRAM's latency (DA rev 132, AR 412 (1)): every request
    // that pays it, a line read (a page-table level's among them) or a
    // write's ack, draws it uniformly from latency_ +- jitter_, from a PRNG
    // keyed by (seed_, the request's arrival order here), never the oracle,
    // so both hosts draw the same and any seed reproduces a run exactly.
    // CCV_TB_LATENCY sets the mean (AR-410), CCV_TB_JITTER the half-width
    // (0: fixed), CCV_TB_SEED the seed; the defaults keep the gate's runs and
    // kernel pins reproducible. No draw may pass CCV_P_TIMEOUT_MEM, the bound
    // CCV_P_TIMEOUT_MEMOP is derived from. The slow regions stay fixed.
    latency_ = envNum(k, "CCV_TB_LATENCY", kLatency, 1, ccv::prov::kTimeoutMem);
    jitter_ = envNum(k, "CCV_TB_JITTER", kJitter, 0, ccv::prov::kTimeoutMem);
    seed_ = envNum(k, "CCV_TB_SEED", kSeed, 0, ~uint64_t(0));
    if (jitter_ >= latency_ || latency_ + jitter_ > ccv::prov::kTimeoutMem)
      k.fail("testbench: latency %llu +- %llu leaves 1..CCV_P_TIMEOUT_MEM (%u)",
             (unsigned long long)latency_, (unsigned long long)jitter_,
             unsigned(ccv::prov::kTimeoutMem));
    std::printf("TESTBENCH latency=%llu jitter=%llu seed=%llu\n", (unsigned long long)latency_,
                (unsigned long long)jitter_, (unsigned long long)seed_);
    // Every warp runs the same code from the same memory: warp 0's record of
    // them stands for all (Kernel::loadOracles holds the others to it).
    for (size_t i = 0; i != k.orcs[0].code.size(); ++i)
      k.mem[k.orcs[0].code_base + i] = k.orcs[0].code[i];
    for (auto &w : k.orcs[0].init_mem)
      for (unsigned b = 0; b != 4; ++b)
        k.mem[w.first + b] = uint8_t(w.second >> (8 * b));
  }
  const char *kind() const override { return "testbench"; }

private:
  /// The placeholder DRAM: kLatency +- kJitter cycles (DA rev 132).
  static constexpr uint64_t kLatency = 20, kJitter = 5, kSeed = 1;
  uint64_t latency_ = kLatency, jitter_ = kJitter, seed_ = kSeed;
  uint64_t drawn_ = 0;                       // requests that drew a latency
  static uint64_t envNum(Kernel &k, const char *name, uint64_t dflt, uint64_t lo, uint64_t hi) {
    const char *v = std::getenv(name);
    if (!v || !*v) return dflt;
    char *end = nullptr;
    const unsigned long long n = std::strtoull(v, &end, 0);
    if (*end || n < lo || n > hi) {
      k.fail("testbench: %s=%s is not in %llu..%llu", name, v,
             (unsigned long long)lo, (unsigned long long)hi);
      return dflt;
    }
    return n;
  }
  /// The next request's latency: latency_ +- jitter_, keyed by arrival order.
  uint64_t draw() {
    uint64_t x = seed_ * 0x9E3779B97F4A7C15ull + ++drawn_;
    x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9ull;
    x = (x ^ (x >> 27)) * 0x94D049BB133111EBull;
    x ^= x >> 31;
    return latency_ - jitter_ + x % (2 * jitter_ + 1);
  }
  /// A slow region, for a warp stalled on a miss as long as DRAM's: a line
  /// at kSlowBase or above answers kSlowLatency cycles after it is asked
  /// for (Daniel, 2026-10-21; the stall kernel). Only the kernels written
  /// for it reach it (stall, provswap, atom, cas, atomf), since it ends at
  /// kSlowEnd.
  static constexpr uint64_t kSlowBase = 0x80000, kSlowLatency = 400;
  /// Two more regions within the slow one's range, for provswap: a line
  /// from kMidBase answers after kMidLatency cycles, and one from kDeepBase
  /// after kDeepLatency, so a warp that misses later than another can be
  /// ready first.
  static constexpr uint64_t kMidBase = 0xA0000, kMidLatency = 250;
  static constexpr uint64_t kDeepBase = 0xC0000, kDeepLatency = 1000;
  /// The slow regions end at kSlowEnd, 1 MiB (AR-410): above it, the page
  /// tables (0xF0 << 40) among them (MI-5 (1)), every line is the placeholder
  /// DRAM's. Up to 4 GB, coremark128's data at 0x110000 took kDeepLatency by
  /// accident and held its memops past their watchdog (TI-531).
  static constexpr uint64_t kSlowEnd = uint64_t(1) << 20;
  static_assert(kDeepLatency <= ccv::prov::kTimeoutMem && kSlowLatency <= ccv::prov::kTimeoutMem,
                "a testbench latency past CCV_P_TIMEOUT_MEM breaks CCV_P_TIMEOUT_MEMOP's derive");
  struct P { uint64_t due; Bits msg; uint64_t tid; bool first = true; };
  /// The read class (AR 412 (3)): each Get's arrival, by source, until its
  /// last beat leaves; the lines answered, the first and last answers' cycles,
  /// and the longest a Get was held here.
  std::map<unsigned, uint64_t> get_at_;
  void answered(const Bits &d) {
    if (d.get(kDOp, 3) != kTlAckData) return;
    const unsigned src = unsigned(d.get(kDSrc, kTlSrcW));
    auto it = get_at_.find(src);
    if (it == get_at_.end()) return;
    if (++beats_[src] != kBeats) return;
    beats_.erase(src);
    k_.peak("rd_tb_hold_max", now_ - it->second);
    get_at_.erase(it);
    if (!k_.cover.count("rd_first")) k_.cover["rd_first"] = now_;
    k_.cover["rd_last"] = now_;
    k_.hit("rd_lines");
  }
  std::map<unsigned, unsigned> beats_;
  /// D beats, in the order they go: bursts by due cycle, ties in arrival
  /// order, each burst's beats together and one a cycle. Responses are
  /// matched by source, not order, so a fast line may pass a slow one: the
  /// draw and the slow regions both do it (AR 412 (1)), and tb_overtaken
  /// counts each response that passes one asked for before it.
  std::deque<P> q_;
  void enqueue(std::vector<P> burst) {
    auto at = q_.begin();
    if (at != q_.end() && !at->first)      // never split the burst going out
      while (at != q_.end() && !at->first) ++at;
    while (at != q_.end() && !(at->first && at->due > burst.front().due)) ++at;
    if (at != q_.end()) k_.hit("tb_overtaken");
    q_.insert(at, burst.begin(), burst.end());
  }
  struct Put { uint64_t addr; Line data{}; std::array<bool, kLine> mask{}; unsigned beats = 0; };
  std::map<unsigned, Put> puts_;             // bursts being received, by source

  Bits dBeat(unsigned op, unsigned src) {
    Bits r = msgOf(ch().ext_exb);
    r.set(kDOp, 3, op);
    r.set(kDSize, 4, kTlSizeLine);
    r.set(kDSrc, kTlSrcW, src);
    r.setBit(kDValid, true);
    return r;
  }

  void work() override {
    const Ch &c = ch();
    while (has(c.exb_ext, 0)) {
      Receiver::Msg m = take(c.exb_ext, 0);
      const Bits &a = m.payload;
      if (!a.bit(kAValid)) { k_.fail("testbench: a link message with no A beat"); continue; }
      const unsigned op = unsigned(a.get(kAOp, 3));
      const unsigned src = unsigned(a.get(kASrc, kTlSrcW));
      const uint64_t addr = a.get(kAAddr, 48);
      if (addr % kLine || a.get(kASize, 4) != kTlSizeLine)
        k_.fail("testbench: not a whole-line access at %llx", (unsigned long long)addr);
      if (op == kTlGet) {
        // The read class's measures (AR 412 (3)): Gets in flight here.
        get_at_[src] = now_;
        k_.peak("rd_tb_inflight_peak", get_at_.size());
        // AccessAckData: the line as a burst of beats, one a cycle.
        Line l{};
        for (unsigned k = 0; k != kLine; ++k) {
          auto it = k_.mem.find(addr + k);
          l[k] = it == k_.mem.end() ? 0 : it->second;
        }
        std::vector<P> burst;
        const uint64_t due = now_ + (addr >= kSlowEnd ? draw()
                          : addr >= kDeepBase  ? kDeepLatency
                          : addr >= kMidBase ? kMidLatency
                          : addr >= kSlowBase ? kSlowLatency
                                              : draw());
        for (unsigned beat = 0; beat != kBeats; ++beat) {
          Bits r = dBeat(kTlAckData, src);
          putBeat(r, kDData, l, beat);
          burst.push_back({due + beat, r, m.tid, beat == 0});
        }
        enqueue(std::move(burst));
      } else if (op == kTlPutFull) {
        // Collect the burst; write and acknowledge once it is whole.
        Put &p = puts_[src];
        if (p.beats == 0) p.addr = addr;
        getBeat(a, kAData, p.data, p.beats);
        for (unsigned k = 0; k != kBeat; ++k)
          p.mask[p.beats * kBeat + k] = a.bit(kAMask + k);
        if (++p.beats == kBeats) {
          for (unsigned k = 0; k != kLine; ++k)
            if (p.mask[k]) k_.mem[p.addr + k] = p.data[k];
          enqueue({{now_ + draw(), dBeat(kTlAck, src), m.tid, true}});
          puts_.erase(src);
        }
      } else {
        k_.fail("testbench: unknown A opcode %u", op);
      }
    }
    if (!q_.empty() && q_.front().due <= now_ && can(c.ext_exb, 0)) {
      answered(q_.front().msg);
      send(c.ext_exb, 0, q_.front().msg, q_.front().tid);
      q_.pop_front();
    }
  }
  bool busy() const override { return !q_.empty() || !puts_.empty(); }
};

// ---- EXB: the core's edge ----------------------------------------------------------

class Exb : public Stub {
public:
  using Stub::Stub;
  const char *kind() const override { return "exb"; }

private:
  std::deque<Q> out_, in_;
  bool corrupted_ = false;
  struct Gather { Line data{}; unsigned beats = 0; };
  std::map<unsigned, Gather> gather_;        // AccessAckData bursts, by source

  // The burst sequencer the flattened bundle stands in for: a line request
  // becomes one A beat (Get) or kBeats of them (PutFullData), and a line's
  // worth of D beats becomes one response to MLC.
  void work() override {
    const Ch &c = ch();
    if (has(c.mlc_exb, 0)) {
      Receiver::Msg m = take(c.mlc_exb, 0);
      const bool wr = get(m.payload, c.mlc_exb, "coh_op") == kCohWrite;
      const Line l = getLine(m.payload, field(c.mlc_exb, "writeback_data").lsb);
      for (unsigned beat = 0; beat != (wr ? kBeats : 1); ++beat) {
        Bits t = msgOf(c.exb_ext);
        t.set(kAOp, 3, wr ? kTlPutFull : kTlGet);
        t.set(kASize, 4, kTlSizeLine);
        t.set(kASrc, kTlSrcW, get(m.payload, c.mlc_exb, "req_id"));
        t.set(kAAddr, 48, get(m.payload, c.mlc_exb, "phys_addr"));
        t.setBit(kAValid, true);
        if (wr) {
          // mlc_exb_req has no byte mask: a write is always a whole line.
          for (unsigned k = 0; k != kBeat; ++k) t.setBit(kAMask + k, true);
          putBeat(t, kAData, l, beat);
        }
        out_.push_back({0, t, m.tid});
      }
    }
    if (has(c.ext_exb, 0)) {
      Receiver::Msg m = take(c.ext_exb, 0);
      const Bits &d = m.payload;
      const unsigned src = unsigned(d.get(kDSrc, kTlSrcW));
      bool whole = true;
      Line l{};
      if (!d.bit(kDValid)) {
        k_.fail("exb: an inbound message with no D beat (probes are not modelled)");
        whole = false;
      } else if (d.get(kDOp, 3) == kTlAckData) {
        Gather &g = gather_[src];
        getBeat(d, kDData, g.data, g.beats);
        whole = ++g.beats == kBeats;
        if (whole) { l = g.data; gather_.erase(src); }
      }
      if (whole && d.bit(kDValid)) {
        Bits r = msgOf(c.exb_mlc);
        putLine(r, field(c.exb_mlc, "line_data").lsb, l);
        put(r, c.exb_mlc, "req_id", src);
        put(r, c.exb_mlc, "probe_type", 0);          // a response, not a probe
        if (k_.brk == "corrupt-req-id" && !corrupted_) {
          put(r, c.exb_mlc, "req_id", get(r, c.exb_mlc, "req_id") ^ 1);
          corrupted_ = true;
        }
        put(r, c.exb_mlc, "miss", 1);
        in_.push_back({0, r, m.tid});
      }
    }
    if (!out_.empty() && can(c.exb_ext, 0)) {
      send(c.exb_ext, 0, out_.front().msg, out_.front().tid);
      out_.pop_front();
    }
    if (!in_.empty() && can(c.exb_mlc, 0)) {
      send(c.exb_mlc, 0, in_.front().msg, in_.front().tid);
      in_.pop_front();
    }
  }
  bool busy() const override {
    return !out_.empty() || !in_.empty() || !gather_.empty();
  }
};

// ---- MLC: no cache yet; forwards, and matches responses in order ------------------

class Mlc : public Stub {
public:
  Mlc(int inst, Kernel &k) : Stub(inst, k), ids_(ch().mlc_exb) {
    // CCV_MLC_WARM=1 (AR-24, AR's rev 182): a warm MLC, every line a hit.
    // It holds its own image of memory, loaded as the testbench's is, keeps
    // it with every write it passes on, and answers every read from it at
    // CCV_LAT_MLC_PIPE, never asking EXB. A timing knob, not the gate's.
    const char *w = std::getenv("CCV_MLC_WARM");
    warm_ = w && *w && *w != '0';
    if (warm_) {
      for (size_t i = 0; i != k.orcs[0].code.size(); ++i)
        img_[k.orcs[0].code_base + i] = k.orcs[0].code[i];
      for (auto &x : k.orcs[0].init_mem)
        for (unsigned b = 0; b != 4; ++b) img_[x.first + b] = uint8_t(x.second >> (8 * b));
    }
  }
  const char *kind() const override { return "mlc"; }

private:
  bool warm_ = false;
  std::unordered_map<uint64_t, uint8_t> img_;
  struct Due { uint64_t at; bool fet; Q q; };
  std::deque<Due> warm_q_;
  Line imgLine(uint64_t a) const {
    Line l{};
    for (unsigned b = 0; b != kLine; ++b) {
      auto it = img_.find(a + b);
      l[b] = it == img_.end() ? 0 : it->second;
    }
    return l;
  }
  enum Who { kDcu, kFet };
  /// What an EXB-side req_id stands for: who asked, and under which of
  /// THEIR ids -- each hop has its own id space.
  struct Owner { Who who; unsigned their_id; bool own = false; };
  struct R { Owner o; Bits msg; uint64_t tid; };
  std::deque<R> to_exb_;
  IdPool ids_;
  std::map<unsigned, Owner> owner_;   ///< by req_id toward EXB
  std::deque<Q> to_dcu_, to_fet_;

  void work() override {
    const Ch &c = ch();
    if (has(c.dcu_mlc, 0)) {
      Receiver::Msg m = take(c.dcu_mlc, 0);
      const unsigned coh = unsigned(get(m.payload, c.dcu_mlc, "coh_op"));
      if (coh == kCohAcquirePerm) {
        // Ownership without data (DCU spec rev 8): one core, nothing to
        // probe, so MLC grants it at once; memory sees the line on its
        // writeback.
        Bits r = msgOf(c.mlc_dcu);
        put(r, c.mlc_dcu, "req_id", get(m.payload, c.dcu_mlc, "req_id"));
        put(r, c.mlc_dcu, "ownership", k_.brk != "deny-ownership");
        to_dcu_.push_back({0, r, m.tid});
      } else if (warm_ && coh != kCohWrite) {
        // Warm: a hit, from MLC's own image, with ownership as on a fill.
        Bits r = msgOf(c.mlc_dcu);
        put(r, c.mlc_dcu, "req_id", get(m.payload, c.dcu_mlc, "req_id"));
        putLine(r, field(c.mlc_dcu, "line_data").lsb, imgLine(get(m.payload, c.dcu_mlc, "phys_addr")));
        put(r, c.mlc_dcu, "miss", 0);
        put(r, c.mlc_dcu, "ownership", coh == kCohAcquireData && k_.brk != "deny-ownership");
        warm_q_.push_back({now_ + ccv::prov::kLatMlcPipe, false, {0, r, m.tid}});
        k_.hit("mlc_warm_hit");
      } else {
      if (warm_) {
        // A write keeps the image current, and goes on to memory as ever.
        const uint64_t a = get(m.payload, c.dcu_mlc, "phys_addr");
        const Line l = getLine(m.payload, field(c.dcu_mlc, "writeback_data").lsb);
        for (unsigned b = 0; b != kLine; ++b) img_[a + b] = l[b];
      }
      Bits e = msgOf(c.mlc_exb);
      put(e, c.mlc_exb, "phys_addr", get(m.payload, c.dcu_mlc, "phys_addr"));
      put(e, c.mlc_exb, "size", kSizeLine);
      // AcquireData is a line read toward memory: ownership is MLC's to give.
      put(e, c.mlc_exb, "coh_op", coh == kCohAcquireData ? unsigned(kCohRead) : coh);
      put(e, c.mlc_exb, "core_id", get(m.payload, c.dcu_mlc, "core_id"));
      putLine(e, field(c.mlc_exb, "writeback_data").lsb,
              getLine(m.payload, field(c.dcu_mlc, "writeback_data").lsb));
      to_exb_.push_back({{kDcu, unsigned(get(m.payload, c.dcu_mlc, "req_id")),
                          coh == kCohAcquireData}, e, m.tid});
      }
    }
    if (has(c.fet_mlc, 0) && warm_) {
      Receiver::Msg m = take(c.fet_mlc, 0);
      Bits r = msgOf(c.mlc_fet);
      put(r, c.mlc_fet, "req_id", get(m.payload, c.fet_mlc, "req_id"));
      putLine(r, field(c.mlc_fet, "line_data").lsb, imgLine(get(m.payload, c.fet_mlc, "phys_addr")));
      warm_q_.push_back({now_ + ccv::prov::kLatMlcPipe, true, {0, r, m.tid}});
      k_.hit("mlc_warm_hit");
    }
    for (auto it = warm_q_.begin(); it != warm_q_.end() && it->at <= now_;) {
      (it->fet ? to_fet_ : to_dcu_).push_back(it->q);
      it = warm_q_.erase(it);
    }
    if (has(c.fet_mlc, 0)) {
      Receiver::Msg m = take(c.fet_mlc, 0);
      Bits e = msgOf(c.mlc_exb);
      put(e, c.mlc_exb, "phys_addr", get(m.payload, c.fet_mlc, "phys_addr"));
      put(e, c.mlc_exb, "size", kSizeLine);
      put(e, c.mlc_exb, "coh_op", kCohRead);
      to_exb_.push_back({{kFet, unsigned(get(m.payload, c.fet_mlc, "req_id"))}, e, m.tid});
    }
    if (!to_exb_.empty() && ids_.any() && can(c.mlc_exb, 0)) {
      R &r = to_exb_.front();
      const unsigned id = ids_.take();
      k_.peak("rd_mlc_ids_peak", ids_.inUse());
      k_.cover["rd_mlc_ids_cap"] = ids_.cap();
      put(r.msg, c.mlc_exb, "req_id", id);
      owner_[id] = r.o;
      send(c.mlc_exb, 0, r.msg, r.tid);
      to_exb_.pop_front();
    }
    if (has(c.exb_mlc, 0)) {
      Receiver::Msg m = take(c.exb_mlc, 0);
      const unsigned id = unsigned(get(m.payload, c.exb_mlc, "req_id"));
      auto it = owner_.find(id);
      if (get(m.payload, c.exb_mlc, "probe_type") != 0) {
        k_.fail("mlc: an inbound probe -- not modelled in S1");
      } else if (it == owner_.end()) {
        k_.fail("mlc: a response for req_id %u, which is not outstanding", id);
      } else {
        const Line l = getLine(m.payload, field(c.exb_mlc, "line_data").lsb);
        if (it->second.who == kDcu) {
          Bits r = msgOf(c.mlc_dcu);
          put(r, c.mlc_dcu, "req_id", it->second.their_id);
          putLine(r, field(c.mlc_dcu, "line_data").lsb, l);
          put(r, c.mlc_dcu, "miss", 1);
          // One core, nothing to probe: an acquire is granted with its line.
          put(r, c.mlc_dcu, "ownership", it->second.own && k_.brk != "deny-ownership");
          to_dcu_.push_back({0, r, m.tid});
        } else {
          Bits r = msgOf(c.mlc_fet);
          put(r, c.mlc_fet, "req_id", it->second.their_id);
          putLine(r, field(c.mlc_fet, "line_data").lsb, l);
          to_fet_.push_back({0, r, m.tid});
        }
        owner_.erase(it);
        ids_.release(id);
      }
    }
    if (!to_dcu_.empty() && can(c.mlc_dcu, 0)) {
      send(c.mlc_dcu, 0, to_dcu_.front().msg, to_dcu_.front().tid);
      to_dcu_.pop_front();
    }
    if (!to_fet_.empty() && can(c.mlc_fet, 0)) {
      send(c.mlc_fet, 0, to_fet_.front().msg, to_fet_.front().tid);
      to_fet_.pop_front();
    }
  }
  bool busy() const override {
    return !to_exb_.empty() || !owner_.empty() || !to_dcu_.empty() ||
           !to_fet_.empty() || !warm_q_.empty();
  }
};

// AR 362, AR 364: ccv_miu_dcu_req's index lead, the lookup's phys_addr bits
// [log2 line + CCV_W_DCU_SET - 1 : log2 line], its set (a sweep's smaller
// CCV_DCU_SETS uses its low bits), whose low clog2(CCV_DCU_BANKS) bits are its
// bank: page offset, the same in the VA and the PA (CCV_DCU_SETS's require).
inline uint64_t indexLeadSet(uint64_t pa) {
  static_assert((1u << 7) == kLine, "a line is 128 bytes");
  return (pa >> 7) & ((uint64_t(1) << ccv::prov::kWDcuSet) - 1);
}

// MA-25: DCU's per-bank queue bounds, MIU's credits for them. A lookup's bank
// is its line address's low clog2(CCV_DCU_BANKS) bits (AR 364). Both stubs
// read the params as defaults and the environment's CCV_DCU_BANK_QDEPTH and
// CCV_DCU_BANK_STDATA as overrides, the same in both, for a test of the hold.
inline unsigned dcuBankOf(uint64_t pa) { return unsigned((pa / kLine) % ccv::kDcuBanks); }
inline unsigned dcuBankEnv(const char *name, unsigned dflt) {
  const char *v = std::getenv(name);
  const unsigned n = v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : dflt;
  return n >= 1 ? n : dflt;
}
inline unsigned dcuBankQdepth() { return dcuBankEnv("CCV_DCU_BANK_QDEPTH", ccv::prov::kDcuBankQdepth); }
inline unsigned dcuBankStdata() { return dcuBankEnv("CCV_DCU_BANK_STDATA", ccv::prov::kDcuBankStdata); }

// ---- DCU: a small L1; a write is read-modify-write of the line ------------------
//
// dcu_mlc_req carries no byte mask, so a partial store cannot go below DCU
// as it arrived: DCU reads the line, merges the bytes the mask selects, and
// writes the whole line. Non-blocking: up to one request to MLC per req_id
// in flight (CCV_P_W_REQ_DCU_MLC, "sixteen fills in flight"), each tracked
// by its id, so a miss does not wait behind another line's (Daniel,
// 2026-10-21: a warp stalled on a long miss must not hold the others' up).
// Requests to one line keep their order: a line with a miss in flight takes
// nothing more until it is answered. One queued request starts a cycle.
class Dcu : public Stub {
public:
  Dcu(int inst, Kernel &k) : Stub(inst, k), ids_(ch().dcu_mlc) {}
  const char *kind() const override { return "dcu"; }

private:
  struct Op { unsigned slot; Bits req; uint64_t tid; };
  std::deque<Op> q_;
  /// A request to MLC in flight, by its req_id: a read's fill, the read half
  /// of a partial store's read-modify-write, or a write awaiting its ack.
  /// kAcquire: a store's line fetched with ownership, then merged; kPerm:
  /// ownership alone, for a store of the whole line; kEvict: a dirty line's
  /// writeback, which answers no one (DCU spec rev 8).
  /// kAtomRead: an atomic's read (AR-21, IS-21), the line with ownership.
  enum Kind { kFill, kRmwRead, kAck, kAcquire, kPerm, kEvict, kAtomRead };
  struct Miss { Op op; Kind kind; uint64_t line; };
  std::map<unsigned, Miss> miss_;
  std::map<unsigned, uint64_t> miss_at_;   ///< each miss's send, the read class's
  std::set<uint64_t> busy_lines_;    ///< lines with a request to MLC in flight
  std::deque<std::pair<uint64_t, Line>> evict_;   ///< dirty lines waiting for a req_id
  IdPool ids_;
  std::deque<Q> to_mlc_, to_miu_;
  /// Refills promised by a notice on ccv_dcu_miu_fill_ntc (OA-23): each
  /// leaves at its cycle on its slot, which keeps a credit back for it
  /// until then (DCU spec, Internals).
  struct Promise { uint64_t at; Q q; uint64_t line; };
  std::deque<Promise> promised_;
  std::map<unsigned, unsigned> resv_;   ///< slot -> promises not yet sent

  /// MA-25: each bank holds at most CCV_DCU_BANK_QDEPTH lookup entries and
  /// CCV_DCU_BANK_STDATA store-data entries, which MIU's credits guarantee,
  /// so DCU refuses a bank past either by name. An entry is held from
  /// arrival until the request leaves the queue (answered, or gone to MLC),
  /// and a store's data the same: merged into an owned line, or carried to
  /// the miss buffer with its miss (a fill uses its own buffer, not these
  /// entries), as the DCU model does. Each leaving owes MIU a return
  /// on ccv_dcu_miu_cred, at most one of each a bank a cycle.
  const unsigned qdepth_ = dcuBankQdepth(), stdata_ = dcuBankStdata();
  std::vector<unsigned> bent_ = std::vector<unsigned>(ccv::kDcuBanks),
                        bstd_ = std::vector<unsigned>(ccv::kDcuBanks),
                        oent_ = std::vector<unsigned>(ccv::kDcuBanks),
                        ostd_ = std::vector<unsigned>(ccv::kDcuBanks);
  bool extra_sent_ = false;
  bool isStore(const Bits &req) const {
    return unsigned(get(req, ch().miu_dcu, "coh_op")) == kCohWrite;
  }
  void admit(const Op &o) {
    const unsigned b = dcuBankOf(get(o.req, ch().miu_dcu, "phys_addr"));
    const bool st = isStore(o.req);
    ++bent_[b];
    if (st) ++bstd_[b];
    if (bent_[b] > qdepth_ || bstd_[b] > stdata_)
      k_.fail("dcu: bank %u holds %u lookup entries and %u store-data entries, past its "
              "credits (CCV_DCU_BANK_QDEPTH %u, CCV_DCU_BANK_STDATA %u; MA-25)",
              b, bent_[b], bstd_[b], qdepth_, stdata_);
  }
  /// The request left its bank's queue: its entry credit goes home.
  void leaveQueue(const Op &o) {
    const unsigned b = dcuBankOf(get(o.req, ch().miu_dcu, "phys_addr"));
    if (bent_[b]) { --bent_[b]; ++oent_[b]; }
  }
  /// A store's write is done: its store-data credit goes home.
  void writeDone(const Op &o) {
    if (!isStore(o.req)) return;
    const unsigned b = dcuBankOf(get(o.req, ch().miu_dcu, "phys_addr"));
    if (bstd_[b]) { --bstd_[b]; ++ostd_[b]; }
  }
  /// The returns owed, one of each a bank a cycle. --break dcu-extra-credit
  /// returns an entry credit MIU never spent, at its first chance, which MIU
  /// must refuse by name.
  void returnCredits() {
    const Ch &c = ch();
    uint64_t ent = 0, std = 0;
    for (unsigned b = 0; b != ccv::kDcuBanks; ++b) {
      if (oent_[b]) ent |= uint64_t(1) << b;
      if (ostd_[b]) std |= uint64_t(1) << b;
    }
    const bool extra = k_.brk == "dcu-extra-credit" && !extra_sent_;
    if (extra) ent |= 1;
    if ((!ent && !std) || !can(c.dcu_cred, 0)) return;
    Bits m = msgOf(c.dcu_cred);
    put(m, c.dcu_cred, "ent_ret", ent);
    put(m, c.dcu_cred, "std_ret", std);
    send(c.dcu_cred, 0, m, makeUid(IdClass::kNone, 0));
    for (unsigned b = 0; b != ccv::kDcuBanks; ++b) {
      if (oent_[b]) { --oent_[b]; k_.hit("dcu_ent_ret"); }
      if (ostd_[b]) { --ostd_[b]; k_.hit("dcu_std_ret"); }
    }
    if (extra) extra_sent_ = true;
  }
  bool owed() const {
    for (unsigned b = 0; b != ccv::kDcuBanks; ++b)
      if (oent_[b] || ostd_[b]) return true;
    return false;
  }
  /// A slot an ordinary response may use: a credit, and one more than its
  /// promises hold back.
  bool free(unsigned slot) {
    return can(ch().dcu_miu, slot) && credits(ch().dcu_miu, slot) > resv_[slot];
  }

  /// L1 (OI-5): a small set-associative array, CCV_DCU_WAYS x CCV_DCU_SETS
  /// (8 x 64 by default; the DCU spec's 8 ways, since 31168a3), so a load that
  /// revisits a line hits, and MIU can complete it at the L1 contract. A hit answers the
  /// cycle it arrives, ahead of any miss in flight: the contract is MIU's to
  /// keep (CCV_LAT_L1_HIT), and an answer early enough lets it.
  /// Write-back and write-allocate, with ownership (DCU spec rev 8; AR,
  /// TI-36): a read's fill installs the line shared; a store to a line DCU
  /// owns merges its bytes there, dirty, and nothing goes to MLC; a store
  /// to a shared line, or a partial miss, fetches the line with ownership,
  /// then merges; a store of the whole line that misses takes ownership
  /// alone. A dirty line leaves only whole, written back when another line
  /// takes its set. One core and no other writer, so nothing probes.
  /// write-through: every store goes to MLC as a read-merge-write, the
  /// policy before rev 8, which the merged values survive but the timing
  /// does not.
  /// CCV_DCU_SETS sets (a power of two) of CCV_DCU_WAYS ways, defaults the
  /// params' (64 and 8, 64 KiB; MA-15), each overridable from the
  /// environment for a sweep; least recently used replaced: the DCU spec's 8
  /// ways, settled by TI rev 234's 1-to-8-way sweep (AR rev 320). Before it
  /// the default was 1 way, and three arrays 64 KiB apart (rbase<<16) fought
  /// for one set (J9). A kernel that needs evictions sets CCV_DCU_WAYS=1.
  static unsigned setsOf() {
    const char *v = std::getenv("CCV_DCU_SETS");
    const unsigned n = v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : ccv::prov::kDcuSets;
    return n >= 1 && n <= 65536 && !(n & (n - 1)) ? n : ccv::prov::kDcuSets;
  }
  const unsigned sets_ = setsOf();
  struct Way {
    bool valid = false; uint64_t line = 0; Line data{}; bool owned = false, dirty = false;
    uint64_t used = 0;
  };
  static unsigned waysOf() {
    const char *v = std::getenv("CCV_DCU_WAYS");
    const unsigned n = v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : ccv::prov::kDcuWays;
    return n >= 1 && n <= 16 ? n : ccv::prov::kDcuWays;
  }
  const unsigned ways_ = waysOf();
  std::vector<Way> l1_ = std::vector<Way>(size_t(sets_) * ways_);
  uint64_t lru_tick_ = 0;
  /// The way holding pa, else the one an install of pa would take: an
  /// invalid way, else the least recently used.
  Way &way(uint64_t pa) {
    Way *set = &l1_[size_t((pa / kLine) % sets_) * ways_];
    Way *victim = &set[0];
    for (unsigned i = 0; i != ways_; ++i) {
      if (set[i].valid && set[i].line == pa) { set[i].used = ++lru_tick_; return set[i]; }
      if (victim->valid && (!set[i].valid || set[i].used < victim->used)) victim = &set[i];
    }
    return *victim;
  }
  const Line *lookup(uint64_t pa) {
    Way &w = way(pa);
    return w.valid && w.line == pa ? &w.data : nullptr;
  }
  /// A read's hit: any valid line for a plain read; for an atomic's read
  /// (coh_op AcquireBlock, IS-21) only a line DCU owns, which the atomic's
  /// write then merges into without a further request (DCU spec rev 8).
  const Line *readHit(const Bits &req) {
    const unsigned co = unsigned(get(req, ch().miu_dcu, "coh_op"));
    const uint64_t pa = get(req, ch().miu_dcu, "phys_addr");
    if (co == kCohRead) return lookup(pa);
    if (co != kCohAcquireData) return nullptr;
    Way &w = way(pa);
    return w.valid && w.line == pa && w.owned ? &w.data : nullptr;
  }
  static bool isRead(unsigned co) { return co == kCohRead || co == kCohAcquireData; }
  /// The harness's view of what memory holds above the testbench.
  void shadow(const Way &w) {
    if (w.valid && w.dirty) k_.dcu_dirty[w.line].assign(w.data.begin(), w.data.end());
  }
  /// A line into its set: a dirty line there of another address is written
  /// back first, whole, and stays busy from now until MLC has it. It waits
  /// for a req_id of its own, ahead of every miss.
  void install(uint64_t pa, const Line &l, bool owned = false, bool dirty = false) {
    Way &w = way(pa);
    if (w.valid && w.dirty && w.line != pa) {
      evict_.push_back({w.line, w.data});
      busy_lines_.insert(w.line);
      k_.hit("dcu_evict");
    }
    w = {true, pa, l, owned, dirty, ++lru_tick_};
    shadow(w);
  }
  /// A store's bytes into a line, under its byte mask.
  void mergeInto(Line &l, const Bits &req) const {
    const Line wd = getLine(req, field(ch().miu_dcu, "write_data").lsb);
    const uint32_t mlsb = field(ch().miu_dcu, "byte_mask").lsb;
    for (unsigned k = 0; k != kLine; ++k)
      if (req.bit(mlsb + k)) l[k] = wd[k];
  }

  /// An uncorrectable error on a read hit (AR 370 (3), (4); DA rev 124;
  /// MA-19), injected: CCV_DCU_UE_INJECT=N takes every Nth read hit as a
  /// double-bit error. The location is the array row the line occupies,
  /// its set and way, never the line's address (a bad bit is physical).
  /// A clean line at a location the table does not hold, with room in it,
  /// is recovered: the location recorded, the line invalidated, the read
  /// refetched as a miss (returns true). Anything else is core-fatal: a
  /// dirty line (its bytes have no other copy), a second UE at a recorded
  /// location (a hard error), or a full table. DCU raises ue on
  /// ccv_dcu_cru_err and withholds the read (returns 2; AR 387, AR 389). A
  /// recovered UE returns 1, none 0. Controls:
  /// ue-no-track never records (every clean UE recovers, however often),
  /// ue-dirty-recover recovers a dirty line too (its bytes are lost).
  int ueOnHit(const Op &o) {
    if (!ue_every_ || ue_raised_ || ++ue_hits_ % ue_every_) return 0;
    const uint64_t pa = get(o.req, ch().miu_dcu, "phys_addr");
    Way &w = way(pa);
    const uint64_t loc = uint64_t(&w - l1_.data());   // set * ways + way
    const bool hard = std::find(ue_track_.begin(), ue_track_.end(), loc) != ue_track_.end();
    const bool full = ue_track_.size() >= ue_track_n_;
    if ((!w.dirty || k_.brk == "ue-dirty-recover") &&
        (k_.brk == "ue-no-track" || (!hard && !full))) {
      if (k_.brk != "ue-no-track") ue_track_.push_back(loc);
      w.valid = false;
      k_.hit("ue_recover");
      return 1;
    }
    ue_raised_ = true;
    k_.mce_raised = true;
    k_.hit("ue_fatal");
    std::fprintf(stderr, "UE dcu: core-fatal at set %llu way %llu (%s), line %llx\n",
                 (unsigned long long)(loc / ways_), (unsigned long long)(loc % ways_),
                 w.dirty ? "dirty" : hard ? "a recorded location" : "table full",
                 (unsigned long long)pa);
    return 2;
  }
  /// Whether a read is a predicate store's merge read (its read-merge-write
  /// drain, MIU spec rev 25, O-63), from the oracle record its identity
  /// names. For control ue-answer-merge alone: DCU decides nothing by it.
  bool mergeRead(const Op &o) const {
    if (uidClass(o.tid) == IdClass::kNone) return false;
    const Record *r = k_.bySeq(uidSeq(o.tid));
    return r && (r->op == "ST_PRED_G" || r->op == "ST_PRED_LOCAL");
  }
  const unsigned ue_every_ = [] {
    const char *v = std::getenv("CCV_DCU_UE_INJECT");
    return v ? unsigned(std::strtoul(v, nullptr, 0)) : 0u;
  }();
  const size_t ue_track_n_ = [] {
    const char *v = std::getenv("CCV_DCU_UE_TRACK");
    return size_t(v && *v ? std::strtoul(v, nullptr, 10) : ccv::prov::kDcuUeTrack);
  }();
  unsigned ue_hits_ = 0;
  std::vector<uint64_t> ue_track_;   ///< recorded locations, cleared only by reset
  bool ue_raised_ = false, ue_sent_ = false;
  /// The config registers ccv_cru_dcu_cfg reaches (cfg_addr is 6 bits).
  static constexpr unsigned kCfgRegs = 64;
  uint32_t cfg_[kCfgRegs] = {};

  /// A response as it leaves: the stored check bits of its line (MA-28 (c),
  /// AR 401), and CCV_DCU_ECC_INJECT=N's single stored-bit error in every
  /// Nth hit, under the check bits of the bit as written, so MIU's syndrome
  /// finds it (the knob that replaced MIU's CCV_MIU_ECC_INJECT). 0: none.
  /// Such a CE answer is no answer to MIU (DI-134; MA revs 441 (2), 443,
  /// 445; TI-729): DCU follows it with a second answer on its req_id and
  /// slot, the line re-read through its corrector (syndrome zero), a
  /// lookup's latency on (ce_again_). ce-second-drop, the control, never
  /// sends it, and MIU must find the id never answered.
  ///
  /// The response's req_id leads it (MA-52 (A), DI-89, AR rev 455): DCU
  /// drives lead_req_id with the slot's valid, a copy of the payload's
  /// req_id, and MIU refuses one that differs, by name. --break
  /// dcu-lead-req-id sends req_id ^ 1 on every response.
  Bits seal(const Q &q) {
    Bits r = q.msg;
    const Ch &c = ch();
    put(r, c.dcu_miu, "lead_req_id",
        get(r, c.dcu_miu, "req_id") ^ (k_.brk == "dcu-lead-req-id" ? 1u : 0u));
    const uint32_t lsb = field(c.dcu_miu, "read_data").lsb;
    Line l = getLine(r, lsb);
    putCheckBits(r, field(c.dcu_miu, "check_bits").lsb, l);
    if (ecc_every_ && get(r, c.dcu_miu, "hit") && ++ecc_hits_ % ecc_every_ == 0) {
      if (k_.brk != "ce-second-drop") {
        // CCV_DCU_CE_SECOND_UE=1 (MI-219): the re-read finds a double-bit
        // error instead, two stored bits of the line's first word under the
        // check bits as written, so MIU's second answer takes the UE path
        // (ue_on_ce_second); DCU then answers as after any UE answer (MA
        // rev 447 (a)), the line refetched clean a lookup later, the id's
        // one answer. A coverage knob, not a control: the run must stay
        // clean, the UE handled as any.
        Bits again = r;
        if (ce_second_ue_) {
          Line u = l;
          u[0] ^= 3u;
          putLine(again, lsb, u);
          ce_again_.push_back({now_ + ccv::prov::kLatL1Hit, {q.slot, again, q.tid}});
          ce_again_.push_back({now_ + 2 * ccv::prov::kLatL1Hit, {q.slot, r, q.tid}});
        } else {
          ce_again_.push_back({now_ + ccv::prov::kLatL1Hit, {q.slot, again, q.tid}});
        }
      }
      l[0] ^= 1u;
      putLine(r, lsb, l);
    }
    return r;
  }
  /// CE answers' second answers, each from its cycle on: the line as
  /// written, under its own check bits.
  struct Again { uint64_t at; Q q; };
  std::deque<Again> ce_again_;
  const unsigned ecc_every_ = [] {
    const char *v = std::getenv("CCV_DCU_ECC_INJECT");
    return v ? unsigned(std::strtoul(v, nullptr, 0)) : 0u;
  }();
  unsigned ecc_hits_ = 0;
  const bool ce_second_ue_ = [] {
    const char *v = std::getenv("CCV_DCU_CE_SECOND_UE");
    return v && std::strtoul(v, nullptr, 0) != 0;
  }();
  /// A response to MIU answers its request by MIU's own req_id.
  Bits rspFor(const Bits &req) {
    Bits r = msgOf(ch().dcu_miu);
    put(r, ch().dcu_miu, "req_id", get(req, ch().miu_dcu, "req_id"));
    return r;
  }
  /// A read that hits: the line, hit set, no MLC miss.
  void hitRsp(const Op &o, const Line &l) {
    Bits r = rspFor(o.req);
    putLine(r, field(ch().dcu_miu, "read_data").lsb, l);
    put(r, ch().dcu_miu, "hit", 1);
    to_miu_.push_back({o.slot, r, o.tid});
  }

  /// A store whose byte mask covers its whole line: nothing of the old line
  /// survives it, so it needs no read (AR-19). skip-read-partial takes every
  /// store for one, and a partial store loses the bytes it does not write.
  bool fullLine(const Bits &req) const {
    if (k_.brk == "skip-read-partial") return true;
    const uint32_t mlsb = field(ch().miu_dcu, "byte_mask").lsb;
    for (unsigned k = 0; k != kLine; ++k)
      if (!req.bit(mlsb + k)) return false;
    return true;
  }

  void mlcReq(unsigned coh, uint64_t pa, const Line *data, const Op &o, Kind kind) {
    const Ch &c = ch();
    Bits r = msgOf(c.dcu_mlc);
    put(r, c.dcu_mlc, "phys_addr", pa);
    put(r, c.dcu_mlc, "coh_op", coh);
    const unsigned id = ids_.take();
    k_.peak("rd_dcu_ids_peak", ids_.inUse());
    k_.cover["rd_dcu_ids_cap"] = ids_.cap();
    put(r, c.dcu_mlc, "req_id", id);
    if (data) putLine(r, field(c.dcu_mlc, "writeback_data").lsb, *data);
    to_mlc_.push_back({0, r, o.tid});
    miss_[id] = {o, kind, pa};
    miss_at_[id] = now_;
    busy_lines_.insert(pa);
  }

  /// AR 362: the lead's set index is a copy of the lookup's phys_addr
  /// bits, bit for bit, and DCU refuses one that differs, by name (--break
  /// dcu-set-lead). The stub reads its set from the payload, so the lead
  /// changes no state here (AR 362 (3)).
  void checkIndexLead(unsigned s, const Bits &req) {
    const Ch &c = ch();
    const uint64_t pa = get(req, c.miu_dcu, "phys_addr");
    const uint64_t set = indexLeadSet(pa);
    const uint64_t ls = get(req, c.miu_dcu, "lead_set_index");
    if (ls != set)
      k_.fail("dcu: slot %u req_id %u lead_set_index %llx is not its phys_addr %llx's set %llx",
              s, unsigned(get(req, c.miu_dcu, "req_id")), (unsigned long long)ls,
              (unsigned long long)pa, (unsigned long long)set);    // MA-30, AR 405 (3): MIU's pa_fold is DCU's own fold of phys_addr,
    // whenever the predictor is on (--break miu-fold-flip).
    const uint64_t pf = get(req, c.miu_dcu, "pa_fold");
    if (wayPredBits() && pf != paFold(pa))
      k_.fail("dcu: slot %u req_id %u pa_fold %llx is not its phys_addr %llx's fold %x",
              s, unsigned(get(req, c.miu_dcu, "req_id")), (unsigned long long)pf,
              (unsigned long long)pa, paFold(pa));
  }

  /// The slot-guarantee level to MIU (slot_guar; AR 497, MI-141, TI-718):
  /// the stub serves every answer in its slot, so it never needs it and
  /// drives 0. CCV_DCU_FORCE_SLOT_GUAR raises it anyway, to exercise MIU's
  /// hold: "P:H" stands it H cycles of every P, "1" is 32:8, "0" or unset
  /// never. It comes from the stub's own counter (CG-5: no input decides).
  const std::pair<unsigned, unsigned> sg_ = [] {
    const char *v = std::getenv("CCV_DCU_FORCE_SLOT_GUAR");
    if (!v || !*v || std::string(v) == "0") return std::pair<unsigned, unsigned>{0, 0};
    if (std::string(v) == "1") return std::pair<unsigned, unsigned>{32, 8};
    char *e = nullptr;
    const unsigned p = unsigned(std::strtoul(v, &e, 10));
    const unsigned h = (e && *e == ':') ? unsigned(std::strtoul(e + 1, nullptr, 10)) : 0;
    if (!p || !h || h >= p) {
      std::fprintf(stderr, "CCV_DCU_FORCE_SLOT_GUAR=%s: want P:H with 0 < H < P, or 1\n", v);
      std::exit(2);
    }
    return std::pair<unsigned, unsigned>{p, h};
  }();
  unsigned sg_n_ = 0;

  void work() override {
    const Ch &c = ch();
    if (sg_.first) {
      fabOut("slot_guar", sg_n_ < sg_.second);
      sg_n_ = (sg_n_ + 1) % sg_.first;
    }
    for (unsigned s = 0; s != kChans[c.miu_dcu].rate; ++s)
      while (has(c.miu_dcu, s)) {
        Receiver::Msg m = take(c.miu_dcu, s);
        // A dropped lookup (MA-27, AR 400): no read, no state, no queue
        // entry, no credit return (MIU refunds its own, DI-12), no answer.
        // dcu-drop-answers serves it anyway, and MIU refuses the answer.
        if (get(m.payload, c.miu_dcu, "drop") && k_.brk != "dcu-drop-answers") continue;
        checkIndexLead(s, m.payload);
        const Op o{s, m.payload, m.tid};
        admit(o);
        const Line *l = readHit(m.payload);
        const int ue = l ? ueOnHit(o) : 0;
        if (ue == 1) {
          // A clean line's UE, recovered: the line is gone, so the read
          // waits its turn as a miss and refetches it.
          q_.push_back(o);
        } else if (ue == 2 &&
                   (k_.ue_withheld.insert(unsigned(get(o.req, c.miu_dcu, "req_id"))), true) &&
                   k_.brk != "ue-answer" &&
                   !(k_.brk == "ue-answer-merge" && mergeRead(o))) {
          // Core-fatal: DCU withholds the read (AR 370 (4), AR 387/389;
          // AR option (3), TI-487). MIU completes a load on the kill, with
          // no data (OA 436); a store whose merge read this was never
          // drains, and RAU's machine-check kill waits for no ack from MIU.
          // Control ue-answer answers it, ue-answer-merge only a predicate
          // store's merge read (predlane's), and MIU refuses the answer.
          leaveQueue(o);
        } else if (l) {
          // A hit answered past a miss in flight or waiting (A-46).
          if (!miss_.empty() || !q_.empty()) k_.hit("hit_under_miss");
          leaveQueue(o);
          hitRsp(o, *l);
        } else {
          q_.push_back(o);
        }
      }
    if (has(c.mlc_dcu, 0)) {
      Receiver::Msg m = take(c.mlc_dcu, 0);
      const unsigned id = unsigned(get(m.payload, c.mlc_dcu, "req_id"));
      auto it = miss_.find(id);
      if (it == miss_.end() || !ids_.release(id)) {
        k_.fail("dcu: MLC answered req_id %u, which is not outstanding", id);
      } else {
        const Miss x = it->second;
        miss_.erase(it);
        // The read class (AR 412 (3)): the longest DCU waited on MLC.
        k_.peak("rd_dcu_hold_max", now_ - miss_at_[id]);
        miss_at_.erase(id);
        if (x.kind == kEvict) {
          busy_lines_.erase(x.line);   // a writeback's ack: memory has the line
        } else {
        // A promised refill keeps its line busy until it leaves (refill), so
        // a read queued behind the fill still answers after it.
        const bool noticed = x.kind == kFill && promise(x);
        if (!noticed) busy_lines_.erase(x.line);
        Bits r = rspFor(x.op.req);
        if (x.kind == kFill) {
          const Line l = getLine(m.payload, field(c.mlc_dcu, "line_data").lsb);
          putLine(r, field(c.dcu_miu, "read_data").lsb, l);
          put(r, c.dcu_miu, "mlc_miss", get(m.payload, c.mlc_dcu, "miss"));
          install(x.line, l);
          if (noticed)
            refill(x.op.slot, r, x.op.tid, unsigned(get(r, c.dcu_miu, "req_id")), x.line);
          else
            to_miu_.push_back({x.op.slot, r, x.op.tid});
        } else if ((x.kind == kAcquire || x.kind == kPerm || x.kind == kAtomRead) &&
                   !get(m.payload, c.mlc_dcu, "ownership")) {
          k_.fail("dcu: MLC answered the acquire of line %llx (req_id %u) without ownership",
                  (unsigned long long)x.line, id);
        } else if (x.kind == kAtomRead) {
          // An atomic's read: the line, owned and clean, to MIU.
          const Line l = getLine(m.payload, field(c.mlc_dcu, "line_data").lsb);
          putLine(r, field(c.dcu_miu, "read_data").lsb, l);
          put(r, c.dcu_miu, "mlc_miss", get(m.payload, c.mlc_dcu, "miss"));
          install(x.line, l, true, false);
          to_miu_.push_back({x.op.slot, r, x.op.tid});
        } else if (x.kind == kAcquire) {
          // The line with ownership: the store's bytes merged, dirty.
          Line l = getLine(m.payload, field(c.mlc_dcu, "line_data").lsb);
          mergeInto(l, x.op.req);
          install(x.line, l, true, true);
          to_miu_.push_back({x.op.slot, r, x.op.tid});   // the store's ack
        } else if (x.kind == kPerm) {
          // Ownership alone: the store wrote every byte.
          install(x.line, getLine(x.op.req, field(c.miu_dcu, "write_data").lsb), true, true);
          to_miu_.push_back({x.op.slot, r, x.op.tid});
        } else if (x.kind == kRmwRead) {
          Line l = getLine(m.payload, field(c.mlc_dcu, "line_data").lsb);
          const Line w = getLine(x.op.req, field(c.miu_dcu, "write_data").lsb);
          const uint32_t mlsb = field(c.miu_dcu, "byte_mask").lsb;
          for (unsigned k = 0; k != kLine; ++k)
            if (x.op.req.bit(mlsb + k)) l[k] = w[k];
          install(x.line, l);
          mlcReq(kCohWrite, x.line, &l, x.op, kAck);
        } else {
          to_miu_.push_back({x.op.slot, r, x.op.tid});   // the write's ack
        }
        }
      }
    }
    // A writeback leaves first. The harness's view keeps the line until it
    // is sent; from there on memory has it, in order ahead of any read.
    while (!evict_.empty() && ids_.any()) {
      if (k_.brk == "drop-writeback") busy_lines_.erase(evict_.front().first);
      else mlcReq(kCohWrite, evict_.front().first, &evict_.front().second,
             Op{0, Bits(), makeUid(IdClass::kTxn, g_unowned_txn++)}, kEvict);
      k_.dcu_dirty.erase(evict_.front().first);
      evict_.pop_front();
    }
    // The oldest queued request whose line has nothing in flight, nor an
    // older request waiting, starts: a hit (a read queued behind the fill
    // that brought its line in hits now, late for the contract, which is
    // MIU's to judge), a whole-line write, or a read to MLC.
    std::set<uint64_t> held;
    for (auto it = q_.begin(); it != q_.end(); ++it) {
      const uint64_t pa = get(it->req, c.miu_dcu, "phys_addr");
      if (busy_lines_.count(pa) || held.count(pa)) { held.insert(pa); continue; }
      const unsigned co = unsigned(get(it->req, c.miu_dcu, "coh_op"));
      const bool rd = isRead(co);
      const Line *l = readHit(it->req);
      // A store to a line DCU owns merges here (DCU spec rev 8).
      Way &wy = way(pa);
      const bool owned_hit = !rd && wy.valid && wy.line == pa && wy.owned &&
                             k_.brk != "write-through";
      if (owned_hit) {
        const Op o = *it;
        q_.erase(it);
        leaveQueue(o);
        writeDone(o);
        mergeInto(wy.data, o.req);
        wy.dirty = true;
        shadow(wy);
        to_miu_.push_back({o.slot, rspFor(o.req), o.tid});
        k_.hit("store_hit");
        break;
      }
      if (!l && (!ids_.any() || !evict_.empty())) break;   // wait, in order
      if (!l && k_.brk == "dcu-one-miss" && !miss_.empty()) break;   // a blocking DCU
      const Op o = *it;
      q_.erase(it);
      leaveQueue(o);
      writeDone(o);   // a store leaving for MLC takes its data to the miss buffer
      if (l) {
        hitRsp(o, *l);
      } else if (!rd && k_.brk == "write-through") {
        if (fullLine(o.req)) {
          const Line w = getLine(o.req, field(c.miu_dcu, "write_data").lsb);
          install(pa, w);
          mlcReq(kCohWrite, pa, &w, o, kAck);
          k_.hit("full_line");
        } else {
          mlcReq(kCohRead, pa, nullptr, o, kRmwRead);
        }
      } else if (!rd && fullLine(o.req)) {
        // The whole line written: ownership alone, no data (AcquirePerm).
        mlcReq(kCohAcquirePerm, pa, nullptr, o, kPerm);
        k_.hit("full_line");
      } else if (!rd) {
        // A partial store, missing or to a shared line: the line with
        // ownership, then the merge (AcquireBlock).
        mlcReq(kCohAcquireData, pa, nullptr, o, kAcquire);
        k_.hit("l1_miss");
      } else if (co == kCohAcquireData) {
        // An atomic's read (IS-21): the line with ownership, held owned so
        // its write merges here.
        mlcReq(kCohAcquireData, pa, nullptr, o, kAtomRead);
        k_.hit("l1_miss");
        k_.hit("atomic_acquire");
      } else {
        mlcReq(kCohRead, pa, nullptr, o, kFill);
        k_.hit("l1_miss");
      }
      break;
    }
    if (!to_mlc_.empty() && can(c.dcu_mlc, 0)) {
      send(c.dcu_mlc, 0, to_mlc_.front().msg, to_mlc_.front().tid);
      to_mlc_.pop_front();
    }
    // Promised refills first: each at its cycle, on its reserved credit.
    for (auto it = promised_.begin(); it != promised_.end();) {
      if (it->at != now_) { ++it; continue; }
      if (!can(c.dcu_miu, it->q.slot))
        k_.fail("dcu: the refill promised on slot %u at cycle %llu has no credit",
                it->q.slot, (unsigned long long)now_);
      else
        send(c.dcu_miu, it->q.slot, seal(it->q), it->q.tid);
      --resv_[it->q.slot];
      busy_lines_.erase(it->line);
      it = promised_.erase(it);
    }
    for (auto it = to_miu_.begin(); it != to_miu_.end();)
      if (free(it->slot)) {
        send(c.dcu_miu, it->slot, seal(*it), it->tid);
        it = to_miu_.erase(it);
      } else {
        ++it;
      }
    for (auto it = ce_again_.begin(); it != ce_again_.end();)
      if (it->at <= now_ && free(it->q.slot)) {
        send(c.dcu_miu, it->q.slot, it->q.msg, it->q.tid);
        it = ce_again_.erase(it);
      } else {
        ++it;
      }
    // The sticky ue level to CRU, sent once it rises (ccv_dcu_cru_err).
    if (ue_raised_ && !ue_sent_ && can(c.dcu_cru_err, 0)) {
      Bits e = msgOf(c.dcu_cru_err);
      put(e, c.dcu_cru_err, "ue", 1);
      put(e, c.dcu_cru_err, "ce_alert", 0);
      send(c.dcu_cru_err, 0, e, makeUid(IdClass::kNone, 0));
      ue_sent_ = true;
    }
    // CRU's config access (ccv_cru_dcu_cfg; PF-62, MA-72): one outstanding,
    // answered here in order. The stub has no prefetcher, so its registers
    // only hold what was written (zero at reset); the register map and its
    // reset values are the DCU model's (the DCU tab's).
    if (has(c.cru_dcu_cfg, 0) && can(c.dcu_cru_cfg_rsp, 0)) {
      const Bits m = take(c.cru_dcu_cfg, 0).payload;
      const unsigned a = unsigned(get(m, c.cru_dcu_cfg, "cfg_addr")) % kCfgRegs;
      const bool wr = get(m, c.cru_dcu_cfg, "cfg_op") != 0;
      if (wr) cfg_[a] = uint32_t(get(m, c.cru_dcu_cfg, "cfg_wdata"));
      Bits r = msgOf(c.dcu_cru_cfg_rsp);
      put(r, c.dcu_cru_cfg_rsp, "cfg_rdata", wr ? 0 : cfg_[a]);
      send(c.dcu_cru_cfg_rsp, 0, r, makeUid(IdClass::kNone, 0));
    }
    returnCredits();
  }
  /// A refill is noticed (OA-23) if the notice's slot and a credit beyond
  /// those already promised are free; else it is sent as it can be.
  bool promise(const Miss &x) {
    return can(ch().fill_ntc, x.op.slot) && credits(ch().dcu_miu, x.op.slot) > resv_[x.op.slot];
  }
  /// A noticed refill: the notice, naming MIU's req_id, launches now, so its
  /// payload lands two cycles on; the refill launches the cycle before its
  /// valid is due, exactly CCV_LAT_FILL_NOTICE cycles after that.
  void refill(unsigned slot, const Bits &r, uint64_t tid, unsigned id, uint64_t line) {
    const Ch &c = ch();
    Bits n = msgOf(c.fill_ntc);
    put(n, c.fill_ntc, "req_id", k_.brk == "notice-wrong-id" ? id ^ 1u : id);
    send(c.fill_ntc, slot, n, tid);
    promised_.push_back({now_ + 1 + ccv::prov::kLatFillNotice +
                             (k_.brk == "late-refill" ? 1 : 0),
                         {slot, r, tid}, line});
    ++resv_[slot];
    k_.hit("fill_notice");
  }

  bool busy() const override {
    return !q_.empty() || !miss_.empty() || !to_mlc_.empty() || !to_miu_.empty() ||
           !promised_.empty() || !ce_again_.empty() || (ue_raised_ && !ue_sent_) || owed();
  }
};

// ---- MIU -------------------------------------------------------------------------

class Miu : public Stub {
public:
  Miu(int inst, Kernel &k)
      : Stub(inst, k), ids_(ch().miu_dcu, "CCV_MIU_DCU_IDS", ccv::kMiuDcuIds), spm_ids_(ch().miu_spm) {}
  const char *kind() const override { return "miu"; }

private:
  /// discarded: a bulk discard covered it before its address came, so the
  /// address ends it with a replay completion (TI-21).
  struct Memop { unsigned slot; Bits msg; uint64_t at; uint64_t tid; bool discarded = false; };
  /// Path A (OA 528; MI-62, TI-627), as the MIU model's: a memop is named by
  /// its rob_tag and its RS_MIU row, unique while the load holds the row,
  /// so a rob_tag OOE reuses under early retirement names a new memop. The
  /// memop tables are keyed by memKey; the ports carry robOf of it.
  static unsigned memKey(unsigned rob_tag, unsigned rs_idx) { return rs_idx << 16 | rob_tag; }
  static unsigned robOf(unsigned key) { return key & 0xffffu; }
  struct Addr { unsigned slot; Bits msg; uint64_t tid; };
  struct LineReq { uint64_t line; Line data{}; std::array<bool, kLine> mask{}; uint16_t sub; };
  struct Job {
    bool store = false;
    unsigned tag = 0, memop_slot = 0, addr_slot = 0, warp = 0;
    unsigned phys_dst = 0, phys_pred = 0;   ///< echoed on miu_rcu_data
    unsigned rs_idx = 0;                    ///< echoed on miu_ooe_cmpl (OA-23)
    unsigned dst_pos = 0, chw = 0;          ///< likewise: the slice a load writes
    uint32_t active = 0;             ///< lanes that may access memory
    uint64_t tid = 0;
    std::array<uint64_t, kLanes> addr{};
    std::vector<LineReq> lines;
    unsigned next = 0, back = 0;     ///< lines requested / answered
    std::map<uint64_t, Line> got;
    bool global = false;             ///< .global: the L1 contract applies
    bool hit = true;                 ///< every line hit in DCU
    bool mlc_miss = false;           ///< some line's fill missed MLC
    uint64_t due = 0;                ///< a global load's L1-contract cycle
    uint64_t serial = 0;             ///< names it to the DCU responses
    uint64_t promised = 0;           ///< a hinted completion's launch cycle, or 0 (OA-23)
    uint64_t sent_at = 0;            ///< its last pass's launch: its last line's send to DCU
    /// MA-54's free cycle as the send path witnessed it at the last line's
    /// send (MA rev 315), apart from freeAt: the release is held to it.
    uint64_t expect_free = 0;
    uint64_t started_at = 0;         ///< the cycle it was launched into jobs_
    /// It holds a return record (MA-54, MI-84): a load off the hit path
    /// before its lookups, as the MIU model's rec (ineligible, a window
    /// miss, or a first pass lost: a line not sent in its start cycle).
    bool rec = false;
    bool freed = false;              ///< its entry and credit freed early (MA-50, MA-54)
    bool frame = false;              ///< its lanes span windows: O-30 frames (AR-23)
    /// MA-4's eligibility lost from the address alone (lane group, page,
    /// bank): never an L1 hit, and MIU says so early with a no-hit (AR 356).
    bool inelig = false;
    /// A predicate transfer (TI-36): one word at lane 0's address. A store
    /// carries its predicate's word, merged into memory's after commit.
    bool pxfer = false;
    unsigned bytes = 4;              ///< per lane: the transfer
    unsigned xsize = 0;              ///< O-80's xfer_size, from the memop
    bool xsigned = false;            ///< and xfer_signed
    uint32_t pdata = 0;
    unsigned rmw = 0;                ///< a predicate store's drain: 1 reading, 2 writing
    unsigned atom = 0;               ///< an atomic's pass (AR-21): 1 its read, 3 its write
    bool moot = false;               ///< a kill supplied lines DCU still owed: its data is moot
    /// .shared (TI's rev 230): SPM's, in passes of at most one word a bank,
    /// not DCU's lines. addr is the CTA-relative offset ccv-sim names, and
    /// paddr SPM's byte address. lines still name what it touches, keyed
    /// apart from .global's (kSpmKey), for the ordering checks.
    bool spm = false;
    struct Pass {
      std::array<uint16_t, ccv::kSpmBanks> word{};
      std::array<bool, ccv::kSpmBanks> used{};
      Line data{};
      std::array<bool, kLine> mask{};
    };
    std::vector<Pass> passes;
    std::array<uint8_t, kLanes> lane_pass{};
    std::array<uint64_t, kLanes> paddr{};
    unsigned pnext = 0, pback = 0;   ///< passes sent / answered
  };
  static_assert(kLine == 4 * ccv::kSpmBanks, "an SPM pass is a line's bytes, a word a bank");
  static constexpr uint64_t kSpmKey = uint64_t(1) << 63;
  /// The line a lane's access lies in, and its byte there: SPM's, keyed
  /// apart, for .shared.
  static uint64_t keyOf(const Job &j, unsigned l) {
    return j.spm ? kSpmKey | (j.paddr[l] / kLine * kLine) : j.addr[l] / kLine * kLine;
  }
  static unsigned offOf(const Job &j, unsigned l) {
    return unsigned((j.spm ? j.paddr[l] : j.addr[l]) % kLine);
  }
  /// A predicate transfer's oracle access: the uop's word, its sub-th of
  /// the instruction's, ascending (TI-36).
  static const MemAcc *xferAcc(const Record *r, uint64_t tid) {
    return r && uidSub(tid) < r->mem.size() ? &r->mem[uidSub(tid)] : nullptr;
  }
  /// A hit's completion and data, held for the contract cycle.
  struct Timed { uint64_t at; Q data, cmpl; bool data_only = false; };
  std::vector<Timed> held_;   ///< ineligible loads' completions, held past the contract (MA-4)
  /// L1 hits queued for their data's cycle, CCV_LAT_L1_ECC ahead of the
  /// completion's contract (AR 368). A line with a non-zero syndrome never
  /// gets here: its answer is withheld for DCU's second (DI-134, TI-729).
  std::deque<Timed> timed_;

  std::map<unsigned, Memop> memop_;
  std::map<unsigned, Addr> addr_wait_;   ///< by rob_tag: addresses ahead of their memop
  /// Sent safe (MA revs 265-266; TI-627), model-only under CCV_MIU_SAFE=1:
  /// the stub never sends the safe beat, but marks a global load safe at its
  /// launch past the fault checks, so the discard rule and its check run.
  const bool safe_on_ = [] {
    const char *v = std::getenv("CCV_MIU_SAFE");
    return v && *v == '1';
  }();
  std::set<unsigned> safe_;   ///< memKeys sent safe, until their completion
  std::map<unsigned, Addr> addr_;
  /// Each CTA slot's .shared region in SPM, its first and last bytes, from
  /// RAU; SPM's requests in flight, by req_id, their job and pass; and the
  /// ones a bulk discard abandoned, by req_id, their warp (TI-21).
  std::map<unsigned, std::pair<uint64_t, uint64_t>> spm_;
  IdPool spm_ids_;
  std::map<unsigned, std::pair<uint64_t, unsigned>> spm_out_;
  std::map<unsigned, unsigned> spm_orphan_;
  /// F-RO's .const range by CTA slot, [base, limit), from RAU (TI-26).
  std::map<unsigned, std::pair<uint64_t, uint64_t>> ro_;
  /// The lanes of a store F-RO refuses (AR's responses TI-26): any lane
  /// whose four bytes touch the launch window (address bits [47:16] equal
  /// to 2, the whole window) or the CTA's .const range. Compared on the
  /// effective address, which this MIU never maps. no-ro drops the check.
  uint32_t roLanes(const Job &j, unsigned cta) const {
    if ((!j.store && !j.atom) || !j.global || k_.brk == "no-ro") return 0;   // an atomic writes
    const auto r = ro_.find(cta);
    const uint64_t base = r == ro_.end() ? 0 : r->second.first;
    const uint64_t limit = r == ro_.end() ? 0 : r->second.second;
    uint32_t ro = 0;
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!(j.active >> l & 1u)) continue;
      const uint64_t a = j.addr[l];
      const bool launch = (a >> 16) == 2 || ((a + 3) >> 16) == 2;
      const bool cnst = a < limit && a + 4 > base;
      if (launch || cnst) ro |= 1u << l;
    }
    return ro;
  }
  /// The launch-slot windows (TI-31, AR's response): by CTA slot, the
  /// sixteen 32-bit words at launch_block_addr + 32 + 8k and their valid
  /// bits. Filled a line at a time on first use; cleared on the slot's
  /// rau_miu_cta and on a kill.
  /// gen counts the clears: a fill sent before one lands nothing.
  /// Entry kLocalBase is O-69's local_base, the word at byte 24 (IS-19).
  /// For the check that a CTA slot names one CTA: each slot's CTA and each
  /// CTA's slot, with the warp first seen naming it.
  std::map<unsigned, std::pair<unsigned, unsigned>> slot_cta_, cta_slot_;
  struct Windows {
    uint64_t block = 0;
    std::array<uint32_t, 17> w{};
    uint32_t valid = 0;
    unsigned gen = 0;
    void clear() { valid = 0; ++gen; }
  };
  std::map<unsigned, Windows> win_;
  /// Each memop's ROB row (OI-85), echoed on its completion.
  std::map<unsigned, unsigned> cmpl_row_;
  /// Each CTA slot's local_base, from its ccv_rau_miu_cta (TI-47).
  std::map<unsigned, uint64_t> lbase_;
  /// A window fill's request to DCU, by req_id: its CTA slot and line, and
  /// the table's gen when it was sent.
  struct Fill { unsigned cta; uint64_t line; unsigned gen; };
  std::map<unsigned, Fill> fills_;
  /// Memops that waited on a fill: an L1 miss, whatever DCU says.
  std::set<unsigned> win_miss_;
  static constexpr unsigned kLocalBase = 16;
  static uint64_t slotAddr(const Windows &t, unsigned k) {
    return k == kLocalBase ? t.block + 24 : t.block + 32 + 8 * k;
  }
  /// Every slot of `t` in `line`, filled from it.
  static void fillWindows(Windows &t, uint64_t line, const Line &d) {
    for (unsigned k = 0; k != 17; ++k) {
      const uint64_t a = slotAddr(t, k);
      if (a / kLine * kLine != line) continue;
      uint32_t v = 0;
      for (unsigned b = 0; b != 4; ++b) v |= uint32_t(d[a % kLine + b]) << (8 * b);
      t.w[k] = v;
      t.valid |= 1u << k;
    }
  }
  void onKill(uint32_t mask, unsigned) override {
    for (auto &t : win_) t.second.clear();
    // OA 436 (TI-485 (5)(a), MA rev 104): MIU completes every memop of a
    // killed warp. A killed warp's atomic keeps its pass and its hold until
    // its write step, whose completion ends it (more 0) and lets the hold
    // go (atomDone); none starts a further pass (OOE's kill_stops).
    // Control kill-drop-atomic: the kill drops the atomic, as before, and
    // its write then finds no read.
    // Its kept entry (AR 436 (c)) goes with it, its credit returned once.
    if (k_.brk == "kill-drop-atomic")
      for (auto it = atom_.begin(); it != atom_.end();) {
        if (!(mask >> (it->second.warp & 31) & 1u)) { ++it; continue; }
        dropKept(it->first);
        it = atom_.erase(it);
      }
    killed_ |= mask;
    // A killed warp's read still owed by DCU is taken as answered now, with
    // no data, and DCU's answer, if one comes, is dropped (kill_drop_):
    // each job, load, store or atomic, then ends on its own path (a
    // promised load at its promise), so MIU owes no killed warp anything.
    // DCU withholds the read a core-fatal UE hit (AR 389), and this is how
    // MIU completes it (OA 436).
    for (Job &j : jobs_) {
      if (!(mask >> (j.warp & 31) & 1u)) continue;
      for (auto o = outstanding_.begin(); o != outstanding_.end();)
        if (o->second.first == j.serial) {
          kill_drop_.insert(o->first);
          j.got[o->second.second] = Line{};
          ++j.back;
          j.moot = true;
          k_.hit("kill_cmpl");
          o = outstanding_.erase(o);
        } else {
          ++o;
        }
    }
    // OA-618 (OI-322): OOE sends no discard for a kill, so the kill itself
    // ends the killed warps' memops, as the MIU model's kill_free_* paths do.
    // Control kill-keeps-memops: the kill ends none of them, as when the
    // discard did, and the kill never completes.
    if (k_.brk != "kill-keeps-memops") killFree(mask);
  }
  /// A kill's end of its warps' memops (OA-618, OI-322): their stores
  /// waiting on retirement are dropped (no retire comes, and the write
  /// never goes), and every memop not yet started, its address come or not,
  /// completes now with status replay. An address that still lands for one
  /// is dropped (kill_noaddr_), as is a retire for a dropped store
  /// (kill_store_). An atomic's step keeps its pass (OA 436); a job in
  /// flight ends on its own path, its owed reads taken as answered above.
  void killFree(uint32_t mask) {
    const Ch &c = ch();
    auto in = [&](unsigned w) { return (mask >> (w & 31) & 1u) != 0; };
    for (auto it = stores_.begin(); it != stores_.end();)
      if (in(it->second.warp)) {
        kill_store_.insert(robOf(it->first));
        k_.hit("kill_free_store");
        it = stores_.erase(it);
      } else {
        ++it;
      }
    std::vector<unsigned> now;
    for (unsigned tag : order_) {
      const Memop &mo = memop_[tag];
      if (!in(unsigned(get(mo.msg, c.ooe_miu, "warp_id")))) continue;
      const unsigned amop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
      if (amop == kMemAtomicRead || amop == kMemAtomicWrite || atom_.count(robOf(tag))) continue;
      if (!addr_.erase(tag)) kill_noaddr_.insert(robOf(tag));
      now.push_back(tag);
    }
    for (unsigned tag : now) {
      replay(tag, memop_[tag]);
      k_.hit("kill_free_unstarted");
    }
  }
  std::set<unsigned> kill_noaddr_;      ///< rob tags a kill ended before their address came
  /// A load's value check. A killed warp's load that ran after the kill
  /// (its memop sent before OOE took the kill) may read past a store the
  /// kill dropped: the check is held (failHeld), and flushHeld drops it
  /// only for a load past what its warp retired, where the value is moot.
  template <class... A> void loadFail(const Job &j, const char *fmt, A... a) {
    if (killed_ >> (j.warp & 31) & 1u) k_.failHeld("miu-killed-load", j.tid, fmt, a...);
    else k_.fail(fmt, a...);
  }
  std::set<unsigned> kill_store_;       ///< rob tags of stores a kill dropped
  uint32_t killed_ = 0;                 ///< warps a kill has ended
  std::set<unsigned> kill_drop_;        ///< req_ids whose answer a kill made moot
  /// An atomic in passes (AR-21, V-72), by rob tag: its lanes' addresses
  /// from its first read, the lanes still to run, this pass's, and the
  /// lines the pass holds from its read to its write's ack. Nothing else
  /// reaches a held line, so no access lands between a lane's read and its
  /// write; a pass takes, for each address, its lowest lane left, so lanes
  /// naming one address run in ascending order, as ccv-sim runs them.
  struct Atom {
    std::array<uint64_t, kLanes> addr{}, paddr{};
    uint32_t left = 0, pass = 0;
    bool global = false, spm = false;
    unsigned warp = 0, bytes = 4, passes = 0;
    std::vector<uint64_t> held;
  };
  std::map<unsigned, Atom> atom_;   ///< by rob tag: an atomic's read and write share it, not its RS row
  /// Whether another atomic's pass holds one of `j`'s lines.
  bool held(const Job &j) const {
    for (const auto &a : atom_)
      if (a.first != robOf(j.tag))
        for (uint64_t h : a.second.held)
          for (const LineReq &b : j.lines)
            if (h == b.line) return true;
    return false;
  }
  std::deque<unsigned> order_;               ///< memops, as OOE issued them
  std::map<unsigned, Job> stores_;           ///< awaiting commit, by rob tag
  std::set<unsigned> ue_pending_;             ///< req_ids past a UE's first answer (MI-20)
  std::map<unsigned, uint64_t> ce_pending_;   ///< req_ids past a CE's first answer, from when (DI-134)
  std::deque<Job> committed_;
  /// A load's fault, held to its L1 contract cycle (V-44).
  std::vector<std::pair<uint64_t, Q>> late_faults_;
  /// Jobs in flight, oldest first, up to CCV_MIU_PIPES (AR-19): each sends
  /// its line requests and completes on its own, so DCU holds requests from
  /// more than one memop and a hit is not held behind an older miss. One
  /// starts a cycle, in issue order; a committed store's write never shares
  /// a line with a job in flight, and a load never with a store's write
  /// queued or in flight, so neither reads a line around the other.
  std::list<Job> jobs_;
  uint64_t serial_ = 0;
  bool dropped_ = false;
  IdPool ids_;
  /// The job and line of each request to DCU, by req_id.
  std::map<unsigned, std::pair<uint64_t, uint64_t>> outstanding_;
  std::deque<Q> to_rcu_, to_ooe_, to_dcu_, to_fet_;
  /// Hints promised to OOE (OA-23), each launched at its cycle; and the
  /// credits held back for hinted completions and their data, by slot.
  struct Hint { uint64_t at; Q q; bool no_hit = false; unsigned tag = 0; };
  std::deque<Hint> hints_;
  std::map<std::pair<unsigned, unsigned>, unsigned> resv_;
  /// The replay drain (TI-21): requests a bulk discard abandoned at DCU, by
  /// req_id, and each warp's count of them. Their responses are dropped,
  /// and a warp is reported ready to RAU when its count returns to zero.
  std::map<unsigned, unsigned> orphan_;
  std::map<unsigned, unsigned> orphans_;
  std::deque<Q> to_rau_;
  /// A slot an ordinary message may use: a credit, and one more than the
  /// hinted completions hold back.
  bool free(unsigned chan, unsigned slot) {
    return can(chan, slot) && credits(chan, slot) > resv_[{chan, slot}];
  }
  bool spare(unsigned chan, unsigned slot) {
    return credits(chan, slot) > resv_[{chan, slot}];
  }

  /// A refill notice (OA-23): its refill's valid lands CCV_LAT_FILL_NOTICE
  /// cycles from now, its payload a cycle later, and a load waiting on
  /// nothing else completes as it lands. So the completion launches then
  /// and its hint CCV_LAT_CMPL_HINT + 1 cycles before, on the completion's
  /// slot, with that slot's credit, the hint's and the data's held back.
  void notice(unsigned id) {
    const Ch &c = ch();
    auto o = outstanding_.find(id);
    if (o == outstanding_.end()) return;   // a notice names what DCU owes; nothing here to hint
    for (Job &j : jobs_) {
      if (j.serial != o->second.first) continue;
      if (j.store || j.promised || j.next != j.lines.size() || j.back + 1 != j.lines.size())
        return;
      const uint64_t at = now_ + ccv::prov::kLatFillNotice + 1;
      const uint64_t h = at - ccv::kLatCmplHint - 1;
      const unsigned ms = j.memop_slot, as = j.addr_slot;
      if (h < now_ + 1 || !spare(c.cmpl_hint, ms) || !spare(c.miu_ooe, ms) ||
          !spare(c.miu_rcu, as))
        return;
      // DCU may send CCV_DCACHE_LOOKUPS notices a cycle (MI-9): a promise
      // whose hint, completion or data slot is already promised for that
      // cycle is declined, and its load completes as a miss. The control
      // --break hint-same-slot promises it anyway.
      if (k_.brk != "hint-same-slot") {
        bool taken = false;
        for (const Hint &x : hints_) taken = taken || (!x.no_hit && x.at == h && x.q.slot == ms);
        for (const Job &y : jobs_)
          taken = taken || (y.promised == at && (y.memop_slot == ms || y.addr_slot == as));
        if (taken) { k_.hit("hint_slot_taken"); return; }
      }
      Bits m = msgOf(c.cmpl_hint);
      put(m, c.cmpl_hint, "rs_idx", j.rs_idx);
      put(m, c.cmpl_hint, "rob_tag", k_.brk == "hint-wrong-tag" ? robOf(j.tag) ^ 1u : robOf(j.tag));
      // safe requires no_hit (schema payload_rules; MA rev 268, TI-629): the
      // stub sets neither. The control --break safe-on-refill sets safe on
      // this refill hint, no_hit clear, which the bank's payload_rule refuses.
      if (k_.brk == "safe-on-refill") put(m, c.cmpl_hint, "safe", 1);
      hints_.push_back({h, {ms, m, j.tid}});
      ++resv_[{c.cmpl_hint, ms}];
      ++resv_[{c.miu_ooe, ms}];
      ++resv_[{c.miu_rcu, as}];
      j.promised = at;
      return;
    }
  }

  /// The slot-guarantee level from DCU (slot_guar; AR 497, MI-141, TI-718):
  /// with it at MIU's input in cycle t - 2, no ccv_miu_dcu_req lookup leaves
  /// in cycle t, on any slot. One cycle into lvl_q_ (CG-5: the level is an
  /// input, so it is flopped before it gates anything), and the send in the
  /// step after that is the one held: sg_held_ is what the level was a step
  /// ago, the value the step's sends obey. The control miu-ignores-level
  /// sends anyway, and the checker bank's level_hold catches it.
  bool lvl_q_ = false, sg_held_ = false;
  bool lookupHeld() {
    if (!sg_held_ || k_.brk == "miu-ignores-level") return false;
    k_.hit("slot_guar_held");
    return true;
  }

  void work() override {
    const Ch &c = ch();
    // A CE's second answer is owed within CCV_P_TIMEOUT_MEM of its first
    // (MA rev 443): ce-second-drop, DCU's control, never sends it.
    for (auto it = ce_pending_.begin(); it != ce_pending_.end();)
      if (now_ - it->second > ccv::prov::kTimeoutMem) {
        k_.fail("miu: req_id %u's second answer after a CE never came (%u cycles)", it->first, unsigned(ccv::prov::kTimeoutMem));
        it = ce_pending_.erase(it);
      } else
        ++it;
    sg_held_ = lvl_q_;
    lvl_q_ = fabIn("slot_guar") & 1;
    // A memop's credit stands for its queue entry (MA-5, AR rev 345): a
    // miss's goes back once every line is sent to DCU and its last pass is
    // past A2 (DA rev 137, PF-55 option B; MA-50, MA-54: freeMissEntries),
    // a hit's or a store's when its last completion leaves, a discard's as it is taken. OOE's select
    // waits for a credit (OI, efe09c78). The control --break
    // memop-credit-on-take returns it on take, as before MA-5: then more
    // memops hold a slot's queue entries than it has credits.
    if (!armed_) {
      armed_ = true;
      at_entry_ = k_.brk != "memop-credit-on-take";
      if (at_entry_) creditAtRelease(c.ooe_miu);
    }
    // The drain level to RAU (ccv_miu_rau_drain; WA-16 (2), AR 475, MA-56):
    // the stub's is all ones, every slot drained (rau-impl.md, task 118:
    // WA-26 (1)). A level channel (schema level; TI-962 (b)): it goes once,
    // the level's one value, with no credit, and RAU keeps the newest.
    if (!drain_sent_) {
      Bits d = msgOf(c.miu_rau_drain);
      put(d, c.miu_rau_drain, "drained_slots", ~uint64_t(0));
      send(c.miu_rau_drain, 0, d, makeUid(IdClass::kNone, 0));
      drain_sent_ = true;
    }
    // DCU's credit returns (MA-25), taken the cycle they land.
    while (has(c.dcu_cred, 0)) {
      const Bits m = take(c.dcu_cred, 0).payload;
      const uint64_t ent = get(m, c.dcu_cred, "ent_ret"), std = get(m, c.dcu_cred, "std_ret");
      for (unsigned b = 0; b != ccv::kDcuBanks; ++b) {
        if (ent >> b & 1u) {
          if (bent_[b] >= int(bqdepth_))
            k_.fail("miu: DCU returned an entry credit for bank %u, which holds all %u (MA-25)",
                    b, bqdepth_);
          else ++bent_[b];
        }
        if (std >> b & 1u) {
          if (bstd_[b] >= int(bstdata_))
            k_.fail("miu: DCU returned a store-data credit for bank %u, which holds all %u (MA-25)",
                    b, bstdata_);
          else ++bstd_[b];
        }
      }
    }
    for (unsigned s = 0; s != kChans[c.fill_ntc].rate; ++s)
      while (has(c.fill_ntc, s))
        notice(unsigned(get(take(c.fill_ntc, s).payload, c.fill_ntc, "req_id")));
    for (auto it = hints_.begin(); it != hints_.end();) {
      if (it->at != now_) { ++it; continue; }
      if (it->no_hit) {
        // A no-hit is advice, never a promise (OA 410): it holds no credit,
        // so a refill hint on its slot this cycle wins, and it is dropped
        // when its slot has no free credit or its load is no longer
        // outstanding (a no-hit on anything else is a protocol error).
        bool refill = false, live = false;
        for (const Hint &h : hints_) refill = refill || (!h.no_hit && h.at == now_ && h.q.slot == it->q.slot);
        for (const Job &j : jobs_) live = live || (!j.store && j.tag == it->tag);
        if (refill || !live || !free(c.cmpl_hint, it->q.slot)) {
          k_.hit("l1_nohit_drop");
        } else {
          send(c.cmpl_hint, it->q.slot, it->q.msg, it->q.tid);
          k_.hit("l1_nohit");
        }
        it = hints_.erase(it);
        continue;
      }
      if (!can(c.cmpl_hint, it->q.slot))
        k_.fail("miu: the hint promised on slot %u at cycle %llu has no credit",
                it->q.slot, (unsigned long long)now_);
      else
        send(c.cmpl_hint, it->q.slot, it->q.msg, it->q.tid);
      --resv_[{c.cmpl_hint, it->q.slot}];
      k_.hit("cmpl_hint");
      it = hints_.erase(it);
    }
    if (has(c.fet_miu, 0)) {
      // Identity translation: the page table is not modelled yet.
      Receiver::Msg m = take(c.fet_miu, 0);
      Bits r = msgOf(c.miu_fet);
      // ppn [31:0] and execute [32] (FA-31 (2), MA 600): every page
      // executable. refill-no-exec: execute clear.
      put(r, c.miu_fet, "itlb_refill", get(m.payload, c.fet_miu, "virtual_page") |
                                            (k_.brk == "refill-no-exec" ? 0 : uint64_t(1) << 32));
      to_fet_.push_back({0, r, m.tid});
    }
    if (has(c.rau_miu, 0)) {
      // A CTA's configuration: of it, F-RO's .const range (TI-26).
      const Bits m = take(c.rau_miu, 0).payload;
      const unsigned cta = unsigned(get(m, c.rau_miu, "cta_slot"));
      ro_[cta] = {get(m, c.rau_miu, "const_base"), get(m, c.rau_miu, "const_limit")};
      spm_[cta] = {get(m, c.rau_miu, "spm_base"), get(m, c.rau_miu, "spm_limit")};
      // And where its launch-slot windows come from; the old launch's go.
      Windows &t = win_[cta];
      t.block = get(m, c.rau_miu, "launch_block_addr");
      t.clear();
      // local_base (TI-47): O-69's spill base and O-83's W, from the CTA's
      // arrival, so neither waits for the launch block's line.
      lbase_[cta] = get(m, c.rau_miu, "local_base");
      // A CTA admitted to the slot (WI-26 (1)): the slot's last CTA, and
      // its pairing with the slot, are no longer the check's.
      if (auto o = slot_cta_.find(cta); o != slot_cta_.end()) {
        auto b = cta_slot_.find(o->second.first);
        if (b != cta_slot_.end() && b->second.first == cta) cta_slot_.erase(b);
        slot_cta_.erase(o);
      }
    }
    for (unsigned s = 0; s != kChans[c.ooe_miu].rate; ++s)
      while (has(c.ooe_miu, s)) {
        Receiver::Msg m = take(c.ooe_miu, s);
        const unsigned tag = unsigned(get(m.payload, c.ooe_miu, "rob_tag"));
        // The memop's pipe footprint (OI-33): its width's span of pipes, from
        // its data position. MIU sizes its per-pipe work by it. A bulk
        // discard's fields are reserved zero (A-41), pipes among them.
        const unsigned chw = unsigned(get(m.payload, c.ooe_miu, "chwidth"));
        const unsigned pos = unsigned(get(m.payload, c.ooe_miu, "dst_pos"));
        const unsigned pipes = unsigned(get(m.payload, c.ooe_miu, "pipes"));
        if (get(m.payload, c.ooe_miu, "mem_op") != kMemBulkDiscard && pipes != maskOf(chw, pos))
          k_.fail("miu: rob tag %u has pipes %x, but a %u-bit memop at position %u takes %x",
                  tag, pipes, 32u >> chw, pos, maskOf(chw, pos));
        // Only a fence carries an ordering (IS-11; AR's response, 0xE).
        const unsigned ord = unsigned(get(m.payload, c.ooe_miu, "ordering"));
        if (ord != 0 && get(m.payload, c.ooe_miu, "mem_op") != kMemFence)
          k_.fail("miu: rob tag %u has ordering %u but is not a fence", tag, ord);
        if (get(m.payload, c.ooe_miu, "mem_op") == kMemBulkDiscard) {
          release(c.ooe_miu, s);   // a discard holds no entry
          discard(m.payload);
          continue;
        }
        // AR 436 (MA-40, TI-619), under the run's declared exemptions: an
        // atomic-write lands in its A1's kept entry, credit-free, so it takes
        // no entry and is owed no credit (exempt). Decided by the declared
        // semantics, which this receiver cannot read off the wire: with the
        // exemptions not in force, every A3 spent a credit, and is a memop
        // like any other here, as before. a3-credit-return (control (ii))
        // takes it as holding a credit, and returns one for it.
        const unsigned amop = unsigned(get(m.payload, c.ooe_miu, "mem_op"));
        if (k_.credit_exempt && amop == kMemAtomicWrite) {
          auto kp = kept_.find(tag);
          if (kp == kept_.end() || kp->second.a3)
            k_.fail("miu: rob tag %u's atomic-write arrived credit-free with no A1 entry kept "
                    "for it (AR 436)", tag);
          else
            kp->second.a3 = true;
          if (k_.brk != "a3-credit-return") exempt(c.ooe_miu, s);
          k_.hit("a3_credit_free");
        }
        if (k_.credit_exempt && amop == kMemAtomicRead) {
          // Kept from its arrival until its A3 completes (AR 436 (b)).
          if (kept_.count(tag))
            k_.fail("miu: rob tag %u's atomic-read arrived with its last pass's entry still kept", tag);
          kept_[tag] = {s};
        }
        // The slot's queue entries: never more than its credits.
        if (k_.credit_exempt && amop == kMemAtomicWrite) {
          // A1's entry, already counted on A1's slot.
        } else {
        k_.peak("memop_entries_peak", entries_[s] + 1);
        k_.cover["rd_memop_cap"] = kChans[c.ooe_miu].credits;
        if (++entries_[s] > kChans[c.ooe_miu].credits)
          k_.fail("miu: %u memops hold queue entries on slot %u, over its %u credits (MA-5)",
                  entries_[s], s, unsigned(kChans[c.ooe_miu].credits));
        }
        if (uidClass(m.tid) != IdClass::kInstr)
          k_.fail("miu: rob tag %u is a memop with id class %u; only a discard may carry none",
                  tag, unsigned(uidClass(m.tid)));
        // The CTA slot OOE stamps, RAU's for the warp (TI-34): the window
        // table, F-RO's range and the launch block are indexed by it.
        {
          const unsigned w = unsigned(get(m.payload, c.ooe_miu, "warp_id"));
          const unsigned cs = unsigned(get(m.payload, c.ooe_miu, "cta_slot"));
          if (k_.cta_slot_of.count(w) && cs != k_.cta_slot_of[w]) {
            k_.fail("miu: rob tag %u (warp %u) names CTA slot %u; RAU gave it %u", tag, w, cs,
                    k_.cta_slot_of[w]);
          }
          // A slot is one CTA's, and a CTA has one slot (CP-30): the warps
          // ccv-sim ran as one CTA share its state here, and no other's.
          // Checked once the slot is RAU's, so a memop is refused once.
          // By the oracle each context runs (WI-26 (1)): the pairs keep
          // oracle indices, which a reused context does not mix.
          else if (const unsigned o = k_.orcIdx(w); o < k_.cta_of.size()) {
            const unsigned cta = k_.cta_of[o];
            auto a = slot_cta_.emplace(cs, std::make_pair(cta, o)).first;
            auto b = cta_slot_.emplace(cta, std::make_pair(cs, o)).first;
            if (a->second.first != cta)
              k_.fail("miu: CTA slot %u holds warp %u of ctaid %u and warp %u of ctaid %u", cs,
                      a->second.second, k_.orcs[a->second.second].ctaid, o, k_.orcs[o].ctaid);
            else if (b->second.first != cs)
              k_.fail("miu: warps %u and %u of ctaid %u name CTA slots %u and %u", b->second.second,
                      o, k_.orcs[o].ctaid, b->second.first, cs);
          }
        }
        const unsigned key = memKey(tag, unsigned(get(m.payload, c.ooe_miu, "rs_idx")));
        memop_[key] = {s, m.payload, now_, m.tid};
        cmpl_row_[key] = unsigned(get(m.payload, c.ooe_miu, "done_row"));   // OI-85
        order_.push_back(key);
        kill_noaddr_.erase(tag);   // the tag is live again
        auto aw = addr_wait_.find(tag);
        if (aw != addr_wait_.end()) {
          addr_[key] = aw->second;
          addr_wait_.erase(aw);
        }
      }
    for (unsigned s = 0; s != kChans[c.rcu_miu].rate; ++s)
      while (has(c.rcu_miu, s)) {
        Receiver::Msg m = take(c.rcu_miu, s);
        // The address carries rob_tag alone: it pairs with that tag's memop
        // still lacking an address, the one such, since a load is safe (and
        // its rob_tag free to reuse) only after its address (MI-62 (1)).
        const unsigned rtag = unsigned(get(m.payload, c.rcu_miu, "rob_tag"));
        unsigned tag = ~0u;
        for (unsigned t : order_)
          if (robOf(t) == rtag && !addr_.count(t)) {
            if (tag != ~0u)
              k_.fail("miu: an address for rob tag %u pairs with two memops (RS rows %u and %u)",
                      rtag, tag >> 16, t >> 16);
            tag = t;
          }
        if (tag == ~0u && kill_noaddr_.erase(rtag)) {   // its memop a kill ended (OI-322)
          k_.hit("kill_addr_late");
          continue;
        }
        if (tag == ~0u) {   // ahead of its memop: it pairs when the memop comes
          if (!addr_wait_.emplace(rtag, Addr{s, m.payload, m.tid}).second)
            k_.fail("miu: two addresses for rob tag %u wait for a memop", rtag);
          continue;
        }
        auto mo = memop_.find(tag);
        if (mo != memop_.end() && mo->second.discarded) {
          replay(tag, mo->second);   // a discarded memop's address: it ends here
          continue;
        }
        addr_[tag] = {s, m.payload, m.tid};
      }
    for (unsigned s = 0; s != kChans[c.ooe_ret].rate; ++s)
      while (has(c.ooe_ret, s)) {
        Receiver::Msg m = take(c.ooe_ret, s);
        const unsigned tag = unsigned(get(m.payload, c.ooe_ret, "rob_tag"));
        // Retirement is store-only, and a store never retires early, so its
        // rob_tag names one store.
        auto it = stores_.begin();
        while (it != stores_.end() && robOf(it->first) != tag) ++it;
        if (it == stores_.end() && kill_store_.erase(tag)) continue;   // a store a kill dropped (OI-322)
        if (it == stores_.end()) {
          k_.fail("miu: retire for rob tag %u, which holds no store", tag);
          continue;
        }
        if (get(m.payload, c.ooe_ret, "commit_or_discard")) {
          if (k_.brk == "drop-store" && !dropped_) dropped_ = true;
          else committed_.push_back(it->second);
        }
        stores_.erase(it);
      }
    for (unsigned s = 0; s != kChans[c.dcu_miu].rate; ++s)
      while (has(c.dcu_miu, s)) {
        Receiver::Msg m = take(c.dcu_miu, s);
        // Matched by req_id, not by slot or arrival order: DCU may answer
        // four outstanding requests in any order.
        const unsigned id = unsigned(get(m.payload, c.dcu_miu, "req_id"));
        // MA-52 (A), DI-89, AR rev 455: the lead is the payload's req_id,
        // bit for bit (--break dcu-lead-req-id).
        const unsigned lid = unsigned(get(m.payload, c.dcu_miu, "lead_req_id"));
        if (lid != id)
          k_.fail("miu: slot %u response req_id %u has lead_req_id %u", s, id, lid);
        // A recovered UE's two answers under one req_id (MI-20; MIU spec rev
        // 163, ECC; DCU slice 2 part 4): a first answer whose line has a
        // double-bit syndrome on any word is no answer. Its completion is
        // withheld and the id stays live, whatever owns it, while DCU
        // invalidates and refetches; the second answer, with a clean line,
        // hit or not (MA rev 447 (a)), is the id's one answer.
        // ue-close-first: the first is taken as the answer, so the second
        // finds its id not outstanding.
        // A CE is answered twice too (DI-134; MA revs 441 (2), 443, 445;
        // TI-729): a first answer with a single-bit syndrome is no answer,
        // and the second, DCU's re-read through its corrector, carries none.
        // The MIU never corrects a line. A UE on that re-read takes the UE
        // path (ue_on_ce_second). ce-close-first takes the CE's first answer,
        // its line uncorrected, as the id's one, so its second finds no id.
        {
          const Line raw = getLine(m.payload, field(c.dcu_miu, "read_data").lsb);
          const uint32_t cb = field(c.dcu_miu, "check_bits").lsb;
          const bool ue = lineUe(raw, m.payload, cb);
          if (ce_pending_.erase(id)) {
            if (ue) {
              k_.hit("ue_on_ce_second");
              ue_pending_.insert(id);
              continue;
            }
            if (!lineClean(raw, m.payload, cb))
              k_.fail("miu: req_id %u's second answer after a CE carries a syndrome", id);
            k_.hit("ce_second_answer");
          } else if (ue_pending_.count(id)) {
            if (!lineClean(raw, m.payload, cb))
              k_.fail("miu: req_id %u's second answer after a UE is not clean", id);
            ue_pending_.erase(id);
            k_.hit("ue_second_answer");
          } else if (ue && k_.brk != "ue-close-first") {
            ue_pending_.insert(id);
            continue;
          } else if (!ue && !lineClean(raw, m.payload, cb) && k_.brk != "ce-close-first") {
            ce_pending_.emplace(id, now_);
            continue;
          }
        }
        auto fl = fills_.find(id);
        if (fl != fills_.end()) {
          // A window fill: every slot its line holds (TI-31).
          Windows &t = win_[fl->second.cta];
          const Line ln = getLine(m.payload, field(c.dcu_miu, "read_data").lsb);
          if (t.gen == fl->second.gen) fillWindows(t, fl->second.line, ln);
          fills_.erase(fl);
          ids_.release(id);
          continue;
        }
        if (k_.ue_withheld.count(id))
          k_.fail("miu: DCU answered req_id %u, a read a core-fatal UE withheld (AR 389)", id);
        if (kill_drop_.erase(id)) {   // a killed warp's read, completed at the kill
          ids_.release(id);
          continue;
        }
        auto orph = orphan_.find(id);
        if (orph != orphan_.end()) {
          // An orphan's response: dropped, no data, no completion (TI-21).
          const unsigned w = orph->second;
          orphan_.erase(orph);
          ids_.release(id);
          if (--orphans_[w] == 0 && k_.brk != "early-ready") ready(w);
          continue;
        }
        auto o = outstanding_.find(id);
        if (o == outstanding_.end()) {
          k_.fail("miu: a DCU response for req_id %u, which is not outstanding", id);
          continue;
        }
        const auto [serial, line] = o->second;
        outstanding_.erase(o);
        ids_.release(id);
        for (Job &j : jobs_)
          if (j.serial == serial) {
            // Every answer taken here is clean: a syndrome withheld it above
            // (a CE's re-read, a UE's refetch), but under ce-close-first.
            j.got[line] = getLine(m.payload, field(c.dcu_miu, "read_data").lsb);
            if (!get(m.payload, c.dcu_miu, "hit")) j.hit = false;
            if (get(m.payload, c.dcu_miu, "mlc_miss")) j.mlc_miss = true;
            ++j.back;
          }
      }

    for (unsigned s = 0; s != kChans[c.spm_miu].rate; ++s)
      while (has(c.spm_miu, s)) {
        Receiver::Msg m = take(c.spm_miu, s);
        const unsigned id = unsigned(get(m.payload, c.spm_miu, "req_id"));
        auto orph = spm_orphan_.find(id);
        if (orph != spm_orphan_.end()) {
          const unsigned w = orph->second;
          spm_orphan_.erase(orph);
          spm_ids_.release(id);
          if (--orphans_[w] == 0 && k_.brk != "early-ready") ready(w);
          continue;
        }
        auto o = spm_out_.find(id);
        if (o == spm_out_.end()) {
          k_.fail("miu: an SPM response for req_id %u, which is not outstanding", id);
          continue;
        }
        const auto [serial, p] = o->second;
        spm_out_.erase(o);
        spm_ids_.release(id);
        if (get(m.payload, c.spm_miu, "conflict_serialization")) k_.hit("spm_wait");
        const Line rd = getLine(m.payload, field(c.spm_miu, "read_data").lsb);
        for (Job &j : jobs_)
          if (j.serial == serial) {
            // A load's lanes of this pass take their bytes, at their place
            // in the line, which is their bank's.
            for (unsigned l = 0; l != kLanes && !j.store; ++l)
              if ((j.active >> l & 1u) && j.lane_pass[l] == p) {
                Line &g = j.got[keyOf(j, l)];
                for (unsigned b = 0; b != j.bytes; ++b) g[offOf(j, l) + b] = rd[offOf(j, l) + b];
              }
            ++j.pback;
          }
      }

    if (jobs_.size() < ccv::kMiuMemopsInflight) start();   // memops in flight (MA-34), not the pipes
    freeMissEntries();
    advance();
    // A hit's data leaves at the contract's data cycle and its completion
    // CCV_LAT_L1_ECC cycles later (AR 368, OA 426: the syndrome stages), or
    // not as a hit at all: if the data has no credit then, both go late and
    // OOE takes it for a miss (A-46), never a completion on time with its
    // data behind it. With no ECC stage the two leave together, as before.
    while (!timed_.empty() && timed_.front().at <= now_) {
      Timed t = timed_.front();
      timed_.pop_front();
      if (t.data_only) {                   // late-hit-data's data, behind
        to_rcu_.push_back(t.data);
        continue;
      }
      constexpr uint64_t kEcc = ccv::prov::kLatL1Ecc;
      if (t.at == now_ && free(c.miu_rcu, t.data.slot) &&
          (kEcc != 0 || free(c.miu_ooe, t.cmpl.slot))) {
        if (kEcc == 0) sendCmpl(t.cmpl.slot, t.cmpl.msg, t.cmpl.tid);
        else late_faults_.push_back({now_ + kEcc, t.cmpl});
        if (k_.brk == "late-hit-data")
          // The data a cycle behind its contract: dependants woken by the
          // contract read the register before the load lands.
          timed_.push_front({now_ + 1, t.data, t.cmpl, true});
        else
          send(c.miu_rcu, t.data.slot, t.data.msg, t.data.tid);
        k_.hit("l1_hit");
      } else {
        // Late: the data goes when it can, and the completion a cycle on,
        // past the contract. Queued for this cycle's drain, the completion
        // could leave in the contract cycle with its data still behind
        // (miu_rcu out of credit, miu_ooe not): OOE takes that for the hit
        // and its woken dependants read the register before the load lands
        // (AR 359 (4): coremark128priv's operand CHECKs).
        to_rcu_.push_back(t.data);
        late_faults_.push_back({now_ + ccv::prov::kLatL1Ecc + 1, t.cmpl});
        k_.hit("l1_late");
      }
    }

    for (auto it = late_faults_.begin(); it != late_faults_.end();)
      if (it->first <= now_) { to_ooe_.push_back(it->second); it = late_faults_.erase(it); }
      else ++it;
    for (auto it = held_.begin(); it != held_.end();)
      if (it->at <= now_) {
        to_rcu_.push_back(it->data);
        to_ooe_.push_back(it->cmpl);
        it = held_.erase(it);
      } else {
        ++it;
      }
    // A completion never leaves ahead of its load's data: OOE wakes the
    // load's dependants on it, hit or miss (OA-23), and they would read the
    // register before the load lands (AR 359 (4)). to_rcu_ drains first, so
    // data and completion may still leave together.
    auto dataQueued = [&](uint64_t tid) {
      for (const Q &q : to_rcu_) if (q.tid == tid) return true;
      return false;
    };
    auto drain = [&](std::deque<Q> &q, unsigned chan) {
      for (auto it = q.begin(); it != q.end();)
        if (free(chan, it->slot) && !(chan == c.miu_ooe && dataQueued(it->tid)) &&
            !(chan == c.miu_dcu && lookupHeld())) {
          if (chan == c.miu_ooe) sendCmpl(it->slot, it->msg, it->tid);
          else send(chan, it->slot, it->msg, it->tid);
          it = q.erase(it);
        } else
          ++it;
    };
    drain(to_fet_, c.miu_fet);
    drain(to_rcu_, c.miu_rcu);
    drain(to_ooe_, c.miu_ooe);
    drain(to_dcu_, c.miu_dcu);
    drain(to_rau_, c.miu_ready);
  }

  /// Whether rob_tag lies in a bulk discard's circular range (branch, tail]
  /// of the same ROB. branch == tail is the whole ROB: a squash to
  /// retirement of a full ROB, since a discard is never sent for an empty
  /// range.
  static bool inRange(unsigned tag, unsigned branch, unsigned tail) {
    const unsigned w = ccv::prov::kWRobIdx, d = 1u << w, mask = d - 1;
    if (tag >> w != branch >> w) return false;
    const unsigned b = branch & mask;
    const unsigned len = (tail - b) & mask;
    return ((tag & mask) - b - 1 & mask) < (len ? len : d);
  }

  /// A bulk discard (A-41; TI-21): the warp's stores in its range are
  /// dropped, and every memop in it that has not completed is completed now
  /// with status replay: one not started yet, or a load in flight, whose
  /// requests to DCU become orphans. A load whose completion is promised by
  /// a hint, or already on its way, completes as it would have: one
  /// completion either way.
  void discard(const Bits &m) {
    const Ch &c = ch();
    const unsigned w = unsigned(get(m, c.ooe_miu, "warp_id"));
    const unsigned branch = unsigned(get(m, c.ooe_miu, "rob_tag"));
    const unsigned tail =
        (branch & ~((1u << ccv::prov::kWRobIdx) - 1)) |
        unsigned(m.get(field(c.ooe_miu, "disp").lsb, ccv::prov::kWRobIdx));
    k_.hit("bulk_discard");
    for (auto it = stores_.begin(); it != stores_.end();)
      if (it->second.warp == w && inRange(robOf(it->first), branch, tail)) it = stores_.erase(it);
      else ++it;
    std::vector<unsigned> now;
    for (unsigned tag : order_) {
      Memop &mo = memop_[tag];
      if (unsigned(get(mo.msg, c.ooe_miu, "warp_id")) != w || !inRange(robOf(tag), branch, tail)) continue;
      // An atomic's step finishes its pass, as OOE's does (atomFinishing).
      const unsigned amop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
      if (amop == kMemAtomicRead || amop == kMemAtomicWrite) continue;
      if (addr_.erase(tag)) now.push_back(tag);
      else mo.discarded = true;   // ended by its address, which is on its way
    }
    for (unsigned tag : now) replay(tag, memop_[tag]);
    for (auto it = jobs_.begin(); it != jobs_.end();) {
      Job &j = *it;
      if (j.store || j.atom || j.warp != w || j.promised || !inRange(robOf(j.tag), branch, tail)) { ++it; continue; }
      // A load sent safe runs to its completion (OA 528); discard-after-safe
      // takes it all the same, which the check catches.
      if (safe_.count(j.tag) && k_.brk != "discard-after-safe") {
        k_.hit("discard_spares_safe");
        ++it;
        continue;
      }
      if (safe_.count(j.tag))
        k_.fail("miu: a bulk discard takes rob tag %u (RS row %u), which MIU sent safe (OA 528)",
                robOf(j.tag), j.rs_idx);
      for (auto o = outstanding_.begin(); o != outstanding_.end();)
        if (o->second.first == j.serial) {
          orphan_[o->first] = w;
          ++orphans_[w];
          k_.hit("orphan");
          o = outstanding_.erase(o);
        } else {
          ++o;
        }
      for (auto o = spm_out_.begin(); o != spm_out_.end();)
        if (o->second.first == j.serial) {
          spm_orphan_[o->first] = w;
          ++orphans_[w];
          k_.hit("orphan");
          o = spm_out_.erase(o);
        } else {
          ++o;
        }
      if (k_.brk != "drop-replay") to_ooe_.push_back({j.memop_slot, replayMsg(j.tag, j.rs_idx), j.tid});
      if (k_.brk == "replay-twice") to_ooe_.push_back({j.memop_slot, cmpl(j), j.tid});
      k_.hit("replay");
      it = jobs_.erase(it);
    }
    // early-ready: reported at the discard, not when its orphans are home.
    if (!orphans_[w] || k_.brk == "early-ready") ready(w);
  }

  /// A memop not started, ended by a discard: its replay completion.
  void replay(unsigned tag, const Memop &mo) {
    const Ch &c = ch();
    // An atomic's step is never replayed (schema text; OA's response re:TI
    // rev 365): a bulk discard exempts it.
    const unsigned mop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
    if (mop == kMemAtomicRead || mop == kMemAtomicWrite || atom_.count(robOf(tag)))
      k_.fail("miu: rob tag %u, an atomic's step, completed with status replay", robOf(tag));
    if (k_.brk != "drop-replay")
      to_ooe_.push_back(
          {mo.slot, replayMsg(tag, unsigned(get(mo.msg, c.ooe_miu, "rs_idx"))), mo.tid});
    k_.hit("replay");
    order_.erase(std::find(order_.begin(), order_.end(), tag));
    memop_.erase(tag);
    win_miss_.erase(tag);
  }

  // The fault lead (OI-125; AR's rev 314, MIU spec rev 61): lead_fault is
  // status == 1, set as the completion leaves, with its valid a cycle ahead
  // of the payload; a replay or a complete one never sets it. --break
  // lead-fault-replay sets it on a replay too (OA rev 376's first rule,
  // status nonzero), and --break lead-fault-drop never sets it on a fault;
  // OOE's equality must refuse both.
  /// A completion to OOE, on the memop's arrival slot. Every memop gets
  /// exactly one (ccv_miu_ooe), so it frees the memop's queue entry, and so
  /// its credit (MA-5), unless a miss's freed once its last pass was past
  /// A2 (freeMissEntries; DA rev 137, MA-54). An atomic's more = 1 is not
  /// a second completion of this memop: OOE re-issues the steps as new memops (AR-21).
  void sendCmpl(unsigned slot, const Bits &m, uint64_t tid) {
    const Ch &c = ch();
    // A load sent safe completes once, with status ok (MA rev 266).
    if (!safe_.empty() &&
        safe_.erase(memKey(unsigned(get(m, c.miu_ooe, "rob_tag")), unsigned(get(m, c.miu_ooe, "rs_idx")))) &&
        get(m, c.miu_ooe, "status") != kStatusComplete)
      k_.fail("miu: rob tag %u, sent safe, completes with status %u",
              unsigned(get(m, c.miu_ooe, "rob_tag")), unsigned(get(m, c.miu_ooe, "status")));
    send(c.miu_ooe, slot, withLead(m), tid);
    // AR 436 (b), under the run's declared exemptions: an atomic's A1 keeps
    // its entry and credit through its own completion, the first of its
    // rob tag's two, and its A3's, the second, frees them: one credit, on
    // A1's slot. A faulted A1 keeps nothing (no A3 follows): its entry
    // frees as any memop's. Controls: a1-credit-at-cmpl returns A1's credit
    // at its own completion as well (iii); a3-credit-return one on A3's
    // slot as well (ii). Each is one credit too many on a slot.
    const unsigned tag = unsigned(get(m, c.miu_ooe, "rob_tag"));
    if (auto kp = kept_.find(tag); kp != kept_.end()) {
      if (!kp->second.a1_done && get(m, c.miu_ooe, "status") != kStatusFault) {
        kp->second.a1_done = true;
        k_.hit("a1_entry_held");
        if (k_.brk == "a1-credit-at-cmpl") release(c.ooe_miu, kp->second.slot);
        return;
      }
      const unsigned a1 = kp->second.slot;
      const bool a3 = kp->second.a1_done;
      kept_.erase(kp);
      if (a3 && k_.brk == "a3-credit-return") release(c.ooe_miu, slot);
      slot = a1;   // the entry, and the credit, are A1's
    }
    // A miss whose entry freed past its last pass's A2 (freeMissEntries,
    // MA-54): its completion frees nothing more.
    if (freed_.erase(tid)) return;
    if (!entries_[slot]) {
      k_.fail("miu: a last completion on slot %u, which holds no memop entry", slot);
      return;
    }
    --entries_[slot];
    if (cred_early_.erase(tid)) return;   // memop-credit-early: given back already
    // miu-keep-credit (MI-8's control): the first memop's credit is never
    // given back, a leak no check but the checkers' quiesced_at_end sees.
    if (k_.brk == "miu-keep-credit" && !kept_credit_) { kept_credit_ = true; return; }
    release(c.ooe_miu, slot);
  }
  bool kept_credit_ = false;
  /// Whether a job's entry may free before its completion (DA rev 137): a
  /// load's, including a predicate load's, that reads DCU's lines; never a
  /// store's (its drain runs after its completion), an atomic's (AR 436:
  /// A1's entry is kept to its A3), or .shared's (no DCU line).
  bool earlyFree(const Job &j) const {
    return !j.store && !j.atom && !j.spm && !j.lines.empty() && !atom_.count(robOf(j.tag)) &&
           !kept_.count(robOf(j.tag));
  }
  /// DA rev 137 (PF-55 option B; MA-50, TI-650..654), amended by MA-54
  /// (MA rev 313; MA rev 312, MA-53 (1); cycles from MI-84): a missed
  /// load's queue entry, and so its ccv_ooe_miu_memop credit, frees once
  /// every line is sent to DCU and its last pass is past A2, at that pass's
  /// launch + 2 (kPastA2), each line still unanswered then held in MIU's
  /// return records (CCV_MIU_MEMOPS_INFLIGHT) and miu_ids. Here a pass is a
  /// line's lookup and its launch that line's send on ccv_miu_dcu, so the
  /// last pass's launch is sent_at.
  ///  (b) A load holding a record (rec: off the hit path before its
  ///      lookups) frees at sent_at + 2, its contract cycle or not.
  ///  (a) One that takes no record (a contracted load whose lookup missed)
  ///      frees once its L1-contract cycle has passed with lines still
  ///      owed, at due + 1 (MI-84: I + 13), and never before sent_at + 2.
  /// A hit (nothing left outstanding) still frees at its completion, and
  /// so do stores, atomics and .shared; discards on take. Its completion
  /// then frees nothing (freed_). memop-credit-early returns the credit at
  /// the first pass's launch, the entry still held to its cycle (advance).
  static constexpr uint64_t kPastA2 = 2;
  uint64_t freeAt(const Job &j) const {
    const uint64_t a2 = j.sent_at + kPastA2;
    return j.rec || !j.global ? a2 : std::max(a2, j.due + 1);
  }
  void freeMissEntries() {
    for (Job &j : jobs_) {
      if (j.freed || !earlyFree(j) || j.next != j.lines.size() || j.back == j.lines.size())
        continue;
      const uint64_t at = freeAt(j);
      // memop-credit-one-early: each miss's credit goes back one cycle
      // before its free cycle, the entry still held to it; vadd4's entries
      // stay within 10, so only the witness below sees it (MA rev 315).
      if (k_.brk == "memop-credit-one-early" && now_ + 1 == at && cred_early_.insert(j.tid).second)
        releaseMissCredit(j, j.memop_slot);
      if (now_ < at) continue;
      const unsigned s = j.memop_slot;
      if (!entries_[s]) {
        k_.fail("miu: a miss's last line sent on slot %u, which holds no memop entry", s);
        continue;
      }
      j.freed = true;
      freed_.insert(j.tid);
      --entries_[s];
      k_.hit("memop_entry_at_send");
      if (j.rec) k_.hit("memop_entry_at_record");
      if (cred_early_.erase(j.tid)) continue;   // memop-credit-early: given back already
      releaseMissCredit(j, s);
    }
  }
  /// A miss's credit, released past its last pass's A2, held to the cycle
  /// the send path witnessed (expect_free; MA-54, MA rev 315).
  void releaseMissCredit(const Job &j, unsigned s) {
    if (now_ != j.expect_free)
      k_.fail("miu: memop rob tag %u's credit returned at cycle %llu, rule says %llu (MA-54)", robOf(j.tag),
              (unsigned long long)now_, (unsigned long long)j.expect_free);
    release(ch().ooe_miu, s);
  }
  std::set<uint64_t> freed_;       ///< tids of misses whose entry freed at the last send
  std::set<uint64_t> cred_early_;  ///< memop-credit-early: tids whose credit went back early
  /// AR 436 (MA-40, TI-619): each atomic's A1 entry kept for its A3, by rob
  /// tag, under the run's declared exemptions: A1's arrival slot, whether
  /// A1 has completed, and whether its A3 has arrived (credit-free).
  struct Kept { unsigned slot = 0; bool a1_done = false, a3 = false; };
  std::map<unsigned, Kept> kept_;
  /// A kept entry released without its A3 (AR 436 (c)): once, on A1's slot,
  /// and no A3 for it may follow. An A1 not yet complete frees it at its own
  /// completion, as any memop's; one complete, here.
  void dropKept(unsigned tag) {
    auto kp = kept_.find(tag);
    if (kp == kept_.end()) return;
    const unsigned s = kp->second.slot;
    const bool done = kp->second.a1_done;
    kept_.erase(kp);
    if (!done) return;
    if (entries_[s]) --entries_[s];
    release(ch().ooe_miu, s);
  }
  bool armed_ = false, at_entry_ = false, drain_sent_ = false;
  std::array<unsigned, 8> entries_{};   ///< queue entries held, by memop slot

  /// DCU's per-bank credits (MA-25), reset full: a lookup goes only with its
  /// bank's entry credit, a store only with that and a store-data credit,
  /// spent at send and returned on ccv_dcu_miu_cred. A request without its
  /// credits is held, oldest first: a held store blocks every younger store
  /// to its bank, a held request every younger one to its line. --break
  /// bank-credit-ignore sends without them (the counts go negative), which
  /// DCU must refuse by name once a bank holds more than its credits.
  const unsigned bqdepth_ = dcuBankQdepth(), bstdata_ = dcuBankStdata();
  std::vector<int> bent_ = std::vector<int>(ccv::kDcuBanks, int(bqdepth_)),
                   bstd_ = std::vector<int>(ccv::kDcuBanks, int(bstdata_));
  std::set<std::pair<uint64_t, size_t>> bank_held_;   ///< (job serial, line) held for a credit
  bool bankCan(unsigned b, bool store) const {
    return k_.brk == "bank-credit-ignore" || (bent_[b] > 0 && (!store || bstd_[b] > 0));
  }
  void bankTake(unsigned b, bool store) {
    --bent_[b];
    if (store) --bstd_[b];
  }

  /// AR 362: the lookup's set index leads it, from the formed address
  /// (the stub's line is its leader's); its bank is the index's low bits
  /// (AR 364). --break dcu-set-lead sends a wrong one, which DCU must refuse
  /// by name. With it, the payload's pa_fold, A2's fold of the same address
  /// (MA-30, AR 405); --break miu-fold-flip flips its low bit, which DCU must
  /// refuse by name too.
  void putIndexLead(Bits &r, uint64_t pa) {
    put(r, ch().miu_dcu, "lead_set_index", indexLeadSet(pa) ^ (k_.brk == "dcu-set-lead" ? 1u : 0u));
    put(r, ch().miu_dcu, "pa_fold", paFold(pa) ^ (k_.brk == "miu-fold-flip" ? 1u : 0u));
  }

  Bits withLead(Bits m) {
    const Ch &c = ch();
    const unsigned st = unsigned(get(m, c.miu_ooe, "status"));
    put(m, c.miu_ooe, "lead_fault",
        (st == kStatusFault && k_.brk != "lead-fault-drop") ||
            (st == kStatusReplay && k_.brk == "lead-fault-replay"));
    return m;
  }

  Bits replayMsg(unsigned tag, unsigned rs_idx) {
    const Ch &c = ch();
    Bits m = msgOf(c.miu_ooe);
    put(m, c.miu_ooe, "rob_tag", robOf(tag));
    put(m, c.miu_ooe, "done_row", cmpl_row_[tag]);   // OI-85
    put(m, c.miu_ooe, "rs_idx", rs_idx);
    put(m, c.miu_ooe, "status", kStatusReplay);
    return m;
  }

  void ready(unsigned w) {
    if (k_.brk == "no-ready") return;
    Bits r = msgOf(ch().miu_ready);
    put(r, ch().miu_ready, "warp_id", w);
    to_rau_.push_back({0, r, makeUid(IdClass::kNone, 0)});
  }

  /// Committed stores first (they are older than anything still issuing),
  /// then the oldest memop whose address has arrived.
  void start() {
    const Ch &c = ch();
    if (!committed_.empty()) {
      if (inFlight(committed_.front(), false)) return;
      if (held(committed_.front())) { k_.hit("atomic_hold_wait"); return; }
      Job &cj = committed_.front();
      // A predicate store drains as a read-merge-write of its word (MIU
      // spec rev 25, O-63): its line read and held, then the merged word
      // written. With no lane in its mask, nothing is read or written.
      if (cj.pxfer) cj.rmw = 1;
      if (!(cj.pxfer && cj.lines.empty())) launch(cj);
      committed_.pop_front();
      return;
    }
    // An atomic's write (AR-21) goes first, wherever it lies in order_ once
    // its data has come: its pass holds lines a memop ahead of it may wait
    // on, so it must never wait behind one.
    for (unsigned t : order_)
      if (addr_.count(t) && get(memop_[t].msg, c.ooe_miu, "mem_op") == kMemAtomicWrite) {
        atomWrite(t);
        return;
      }
    if (order_.empty()) return;
    // Memops are ordered within a warp only (OI-15). The oldest goes first;
    // but when it is a load held by an older store of its own warp that
    // has not committed (st_ld_wait), each other warp's oldest memop may
    // start instead, one a cycle. Otherwise that warp's wait would hold
    // every warp's memops and their credits, and a demotion's bulk discard,
    // the store's only way out once its warp is demoted, would find no
    // credit to come on (MI-228: coremark128 under the MIU and DCU stubs).
    // stld-blocks-all: the head holds every warp, as before.
    const unsigned head = order_.front();
    if (startMemop(head) != Start::kStLd || k_.brk == "stld-blocks-all") return;
    k_.hit("st_ld_bypass_try");
    std::set<unsigned> warps{warpOf(head)};
    for (unsigned t : std::vector<unsigned>(order_.begin(), order_.end()))
      if (warps.insert(warpOf(t)).second && startMemop(t) == Start::kActed) {
        k_.hit("st_ld_bypass");
        return;
      }
  }

  unsigned warpOf(unsigned tag) {
    return unsigned(get(memop_[tag].msg, ch().ooe_miu, "warp_id"));
  }

  /// What starting memop `tag` did: started or otherwise acted on it, or
  /// waited, or waited on an older store of its warp (st_ld_wait).
  enum class Start { kActed, kWait, kStLd };
  Start startMemop(const unsigned tag) {
    const Ch &c = ch();

    auto a = addr_.find(tag);
    if (a == addr_.end()) return Start::kWait;
    const Memop &mo = memop_[tag];
    // The launch-slot form (TI-31): its window must be in the table. If not,
    // the memop waits, and every one behind it, while its line is read: an
    // L1 miss, never a hit (AR's response). no-window-fill: the table is
    // taken as filled, its words zero.
    const bool slot = get(mo.msg, c.ooe_miu, "slot_form") != 0;
    // The interleaved local form (IS-19) takes local_base from the CTA's
    // ccv_rau_miu_cta (TI-47), so it never waits for the line.
    const bool local = get(mo.msg, c.ooe_miu, "local_form") != 0;
    const unsigned cta = unsigned(get(mo.msg, c.ooe_miu, "cta_slot"));
    const unsigned k = unsigned(get(mo.msg, c.ooe_miu, "arg_slot"));
    if (slot && k_.brk != "no-window-fill" && !(win_[cta].valid >> k & 1u)) {
      const uint64_t line = slotAddr(win_[cta], k) / kLine * kLine;
      win_miss_.insert(tag);
      for (const auto &f : fills_)
        if (f.second.cta == cta && f.second.line == line && f.second.gen == win_[cta].gen)
          return Start::kWait;                                               // on its way
      for (unsigned s = 0; s != kChans[c.miu_dcu].rate; ++s) {
        if (!free(c.miu_dcu, s) || !ids_.any()) continue;
        if (lookupHeld()) break;                                // slot_guar (MI-141)
        if (!bankCan(dcuBankOf(line), false)) { k_.hit("credit_hold"); break; }   // MA-25
        bankTake(dcuBankOf(line), false);
        Bits r = msgOf(c.miu_dcu);
        const unsigned id = ids_.take();
        put(r, c.miu_dcu, "req_id", id);
        k_.peak("rd_miu_ids_peak", ids_.inUse());
        k_.cover["rd_miu_ids_cap"] = ids_.cap();
        put(r, c.miu_dcu, "phys_addr", line);
        putIndexLead(r, line);
        put(r, c.miu_dcu, "size", kSizeLine);
        put(r, c.miu_dcu, "coh_op", kCohRead);
        send(c.miu_dcu, s, r, makeUid(IdClass::kTxn, uidSeq(mo.tid), 0, /*owned=*/true));
        fills_[id] = {cta, line, win_[cta].gen};
        k_.hit("window_fill");
        k_.hit("dcu_lookups");
        break;
      }
      return Start::kActed;
    }
    // A fence (IS-11): every older store of its warp written to DCU before
    // it completes, so what follows it, a barrier arrive among them (TI-40),
    // comes after those writes are visible to every warp. Memops arrive in
    // program order per warp, so the warp's stores still uncommitted here are
    // all older; one committed but not yet written waits in committed_ or in
    // flight. No kernel here can see a fence that does not wait: this MIU
    // also holds any load while a store to its line is in flight.
    if (get(mo.msg, c.ooe_miu, "mem_op") == kMemFence) {
      const unsigned w = unsigned(get(mo.msg, c.ooe_miu, "warp_id"));
      bool pending = false;
      for (const auto &st : stores_) pending = pending || st.second.warp == w;
      for (const Job &cj : committed_) pending = pending || cj.warp == w;
      for (const Job &f : jobs_) pending = pending || (f.store && f.warp == w);
      if (pending) { k_.hit("fence_wait"); return Start::kWait; }
      Job f;
      f.tag = tag;
      f.warp = w;
      f.memop_slot = mo.slot;
      f.rs_idx = unsigned(get(mo.msg, c.ooe_miu, "rs_idx"));
      f.tid = a->second.tid;
      to_ooe_.push_back({f.memop_slot, cmpl(f), f.tid});
      order_.erase(std::find(order_.begin(), order_.end(), tag));
      memop_.erase(tag);
      addr_.erase(a);
      k_.hit("fence");
      return Start::kActed;
    }
    Job j;
    j.tag = tag;
    const unsigned mop = unsigned(get(mo.msg, c.ooe_miu, "mem_op"));
    j.store = mop == kMemStore || mop == kMemPredStore;
    j.atom = mop == kMemAtomicRead ? 1u : 0u;
    j.pxfer = mop == kMemPredLoad || mop == kMemPredStore;
    j.memop_slot = mo.slot;
    j.warp = unsigned(get(mo.msg, c.ooe_miu, "warp_id"));
    j.phys_dst = unsigned(get(mo.msg, c.ooe_miu, "phys_dst"));
    j.phys_pred = unsigned(get(mo.msg, c.ooe_miu, "phys_pred"));
    j.rs_idx = unsigned(get(mo.msg, c.ooe_miu, "rs_idx"));
    j.dst_pos = unsigned(get(mo.msg, c.ooe_miu, "dst_pos"));
    j.chw = unsigned(get(mo.msg, c.ooe_miu, "chwidth"));
    j.xsize = unsigned(get(mo.msg, c.ooe_miu, "xfer_size"));
    j.xsigned = get(mo.msg, c.ooe_miu, "xfer_signed") != 0;
    j.addr_slot = a->second.slot;
    j.tid = a->second.tid;
    // The L1 contract (A-46, A-61): a hit's completion reaches OOE at its
    // issue + CCV_LAT_L1_CMPL. The memop's arrival says when OOE issued it,
    // since it left on that cycle and the link is fixed, so the completion
    // must leave MIU CCV_LAT_L1_CMPL less both crossings after it arrived.
    // Timed from the issue, not from when MIU got to it: a load MIU starts
    // late cannot be a hit, and one whose address came early is not early.
    j.due = mo.at + ccv::prov::kLatL1Cmpl - crossing(c.ooe_miu) - crossing(c.miu_ooe) -
            (k_.brk == "early-hit" ? 1 : 0);
    const Bits &am = a->second.msg;
    // Two DIFFERENT masks: the issue mask from OOE, and active = issue AND
    // guard from RCU. They differ for any predicated op, correctly; what
    // must hold is that no lane is active outside the issue group.
    j.active = uint32_t(get(am, c.rcu_miu, "active_mask"));
    const uint32_t issue = uint32_t(get(mo.msg, c.ooe_miu, "issue_mask"));
    // The AGU (§5.1): .global is (base << 16) + (index << scale) + disp, and
    // the scale is log2 of the element size, from chwidth, when enabled.
    // .shared has no window shift. disp is sign-extended from CCV_W_DISP.
    const FieldDesc &df = field(c.ooe_miu, "disp");
    const uint64_t draw = get(mo.msg, c.ooe_miu, "disp");
    const int64_t disp = int64_t(draw << (64 - df.width)) >> (64 - df.width);
    const unsigned chw = unsigned(get(mo.msg, c.ooe_miu, "chwidth"));
    // O-80: a sized form's transfer is its opcode's, else rdata's width;
    // the scale, alignment and bytes moved all follow the transfer.
    // xfer-ignored: the transfer taken from rdata's width alone.
    const unsigned xs = k_.brk == "xfer-ignored" ? 0u : j.xsize;
    const unsigned nb = k_.brk == "wide-xfer" ? 4u : xs == 1 ? 1u : xs == 2 ? 2u : spanOf(chw);
    j.bytes = nb;
    const unsigned sh = get(mo.msg, c.ooe_miu, "scale_en") ? (nb == 4 ? 2u : nb == 2 ? 1u : 0u) : 0;
    const bool global = get(mo.msg, c.ooe_miu, "space") == kSpaceGlobal;
    j.global = global;
    // The base is per lane (TI-32), or a launch slot's window (TI-31).
    // window-from-base: a slot form's window taken from base_per_lane.
    if (win_miss_.count(tag)) j.hit = false;
    const bool from_win = slot && k_.brk != "window-from-base";
    if (slot) k_.hit("slot_form");
    // O-69's address (IS-19): lane l's byte b of the warp's spill frame is
    // ((local_base + CCV_LANE_CONTEXTS) << 16) + (ctx << 22) + 128 (b / 4)
    // + 4l + b % 4, ctx the warp's hardware context, which MIU forms from
    // the memop's warp_id and its core's index (OA's proposal IS-19).
    // local-no-ctx: ctx taken as 0, so every warp spills to one frame.
    // local-base-slot: local_base taken from the wrong word, launch slot 0's,
    // which is 0 here.
    const uint64_t lbase = k_.brk == "local-base-slot" ? 0 : lbase_[cta];
    const uint64_t ctx = k_.brk == "local-no-ctx"
                             ? 0 : (uint64_t(ccv::prov::kCoreId) << ccv::kWWarpId) | j.warp;
    auto localAddr = [&](uint64_t b, unsigned l) {
      return ((lbase + ccv::prov::kLaneContexts) << 16) + (ctx << 22) + 128 * (b / 4) + 4 * l + b % 4;
    };
    // A predicate transfer has one address, lane 0's base whether or not
    // lane 0 is active (O-62), and moves a predicate's word: every active
    // lane names it, so F-RO's lanes and a fault's are the issue mask's.
    // xfer-low-lane: the lowest active lane's base, the slot that moves
    // when a group splits.
    if (j.pxfer) {
      const unsigned bl = k_.brk == "xfer-low-lane" && j.active ? __builtin_ctz(j.active) : 0;
      // In the local form, warp-scoped: the formula's address with l = 0.
      const uint64_t a =
          local ? localAddr(uint64_t(disp), 0)
                : (uint64_t(getLane(am, c.rcu_miu, "base_per_lane", bl)) << (global ? 16 : 0)) +
                      uint64_t(disp);
      for (unsigned l = 0; l != kLanes; ++l)
        if ((j.active >> l) & 1u) j.addr[l] = a;
      j.pdata = getLane(am, c.rcu_miu, "store_data", 0);
    }
    for (unsigned l = 0; l != kLanes && !j.pxfer; ++l)
      if ((j.active >> l) & 1u && local) {
        j.addr[l] = localAddr(uint64_t(disp), l);
      } else if ((j.active >> l) & 1u) {
        const uint64_t b = from_win ? uint64_t(win_[cta].w[k])
                                    : uint64_t(getLane(am, c.rcu_miu, "base_per_lane", l));
        j.addr[l] = (b << (global ? 16 : 0)) +
                    (uint64_t(getLane(am, c.rcu_miu, "index_per_lane", l)) << sh) +
                    uint64_t(disp);
      }
    // O-83 (option W, DA tab rev 95; ISA section 5.9): a .global access in a
    // form that takes rbase is interleaved when lane d's rbase lies in the
    // private run, d the lowest lane of the ISSUE mask whether or not its
    // predicate is set. W = local_base + %privoff, local_base from the CTA's
    // ccv_rau_miu_cta (TI-47). Each lane's offset b is its own, from
    // its own rbase; lane l's byte b is at R(ctx) + 128 (b / 4) + 4l + b % 4,
    // past the run's own windows, and b outside [0, L) is F-ADDR, as is an
    // ordinary access into the run's own windows, which name logical offsets
    // only. ld.pred/st.pred: lane d's b with l = 0. The launch-slot and
    // local forms, and .shared, are never interleaved.
    // priv-lane0: the decision on lane 0's rbase (ccv-sim's
    // -ccv-test-priv-lane0), which a diverged group with lane 0 off gets wrong.
    // priv-no-ctx: R(ctx) taken at ctx 0, so every warp shares one region.
    uint32_t pbad = 0;
    if (global && issue) {
      const uint64_t W = lbase_[cta] + 3ull * ccv::prov::kLaneContexts;
      const unsigned pk = unsigned(__builtin_ctz(ccv::prov::kPrivWindows));
      const int64_t L = int64_t(ccv::prov::kPrivWindows) << 16;
      const unsigned d = k_.brk == "priv-lane0" ? 0u : unsigned(__builtin_ctz(issue));
      const uint64_t rbd = getLane(am, c.rcu_miu, "base_per_lane", d);
      if (!slot && !local && (rbd >> pk) == (W >> pk)) {
        const uint64_t pctx = k_.brk == "priv-no-ctx" ? 0 : ctx;
        const uint64_t R = ((W + ccv::prov::kPrivWindows) << 16) + pctx * 32 * uint64_t(L);
        auto bOf = [&](unsigned l, bool idx) {
          const int64_t rb = int64_t(getLane(am, c.rcu_miu, "base_per_lane", l));
          const int64_t ix = idx ? int64_t(uint64_t(getLane(am, c.rcu_miu, "index_per_lane", l)) << sh) : 0;
          return ((rb - int64_t(W)) << 16) + ix + disp;
        };
        auto cell = [&](int64_t b, unsigned l) {
          return R + 128 * uint64_t(b / 4) + 4 * uint64_t(l) + uint64_t(b % 4);
        };
        const int64_t bd = bOf(d, false);
        for (unsigned l = 0; l != kLanes; ++l) {
          if (!((j.active >> l) & 1u)) continue;
          const int64_t b = j.pxfer ? bd : bOf(l, true);
          if (b < 0 || b >= L) pbad |= 1u << l;
          else j.addr[l] = cell(b, j.pxfer ? 0u : l);
        }
        k_.hit("priv_form");
      } else {
        for (unsigned l = 0; l != kLanes; ++l)
          if ((j.active >> l & 1u) && !local && (j.addr[l] >> 16 >> pk) == (W >> pk)) pbad |= 1u << l;
      }
    }
    // .shared (CP-33): the offset into the CTA's region, modulo 2^32, which
    // ccv-sim names; SPM's byte address is the region's first byte plus it.
    // An SPM access is never an L1 hit. ccv-sim keeps the carry (task: CP-33),
    // so no kernel here crosses 2^32.
    j.spm = !global;
    if (j.spm) {
      j.hit = false;
      const auto sp = spm_.find(cta);
      const uint64_t sbase = sp == spm_.end() ? 0 : sp->second.first;
      for (unsigned l = 0; l != kLanes; ++l)
        if ((j.active >> l) & 1u) {
          j.addr[l] &= 0xffffffffu;
          j.paddr[l] = sbase + j.addr[l];
        }
    }
    // Lines touched by ACTIVE lanes, in first-touch order; each lane moves
    // the transfer above (AR-24 (d): its data register's width, 4, 2 or 1
    // bytes, or O-80's sized form's). An inactive lane's address is never
    // looked at. wide-xfer: every access moves four bytes, as the
    // 32-bit-only stubs did.
    std::map<uint64_t, size_t> at;
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!((j.active >> l) & 1u)) continue;
      // one-line: MIU takes the warp's access to lie in the line its first
      // active lane falls in, so the lanes past a line boundary are wrong.
      const uint64_t line = k_.brk == "one-line" && !j.lines.empty() ? j.lines[0].line : keyOf(j, l);
      if (!at.count(line)) {
        at[line] = j.lines.size();
        j.lines.push_back({line, {}, {}, uint16_t(j.lines.size())});
      }
      if (j.store && !j.pxfer) {   // a predicate store's word lands at its drain's merge
        LineReq &lr = j.lines[at[line]];
        const uint32_t v = getLane(am, c.rcu_miu, "store_data", l);
        for (unsigned b = 0; b != nb; ++b) {
          const unsigned off = offOf(j, l) + b;
          lr.data[off] = uint8_t(v >> (8 * b));
          lr.mask[off] = true;
        }
      }
    }
    // A load waits, and every memop behind it, while a store's write to one
    // of its lines is in flight: DCU would answer it from the line as it was.
    if (!j.store && inFlight(j, true)) return Start::kWait;
    // It also waits while an OLDER store of its warp to one of its lines
    // has not committed (MIU's disambiguation, MIU spec): this MIU forwards
    // nothing, so the load reads the line once the store's write has
    // landed. Memops issue in program order per warp (OI-15), so every
    // older store is already here; a younger one's write the load must not
    // see, and is not waited for (spinwait: lane 0's flag load behind lane
    // 1's store; AR's response TI-27 (d)).
    // no-st-wait: the load reads past the older store, and sees the flag
    // still clear.
    if (!j.store && k_.brk != "no-st-wait" && olderStore(j)) { k_.hit("st_ld_wait"); return Start::kStLd; }
    // And while an atomic's pass holds one of its lines (V-72). A store
    // waits at its drain.
    if (!j.store && held(j)) { k_.hit("atomic_hold_wait"); return Start::kWait; }
    if (j.active & ~issue)
      k_.fail("miu: rob tag %u has active lanes %08x outside its issue group",
              tag, j.active & ~issue);
    check(j, am);
    if (j.spm && !j.atom) formPasses(j, am);   // an atomic's, by its pass
    if (j.pxfer) k_.hit("pred_xfer");
    if (local) k_.hit("local_form");
    if (j.lines.size() > 1) k_.hit("line_split");
    // AR-23's measure: an access whose active lanes lie in more than one
    // 64 KiB window, as every O-30 frame access does.
    for (unsigned l = 0; l != kLanes; ++l)
      if ((j.active >> l & 1u) && j.global &&
          j.addr[l] >> 16 != j.addr[__builtin_ctz(j.active)] >> 16)
        j.frame = true;
    k_.peak("lines_peak", j.lines.size());
    if (j.store)
      for (const LineReq &lr : j.lines)
        if (std::count(lr.mask.begin(), lr.mask.end(), true) != int(kLine)) k_.hit("partial_line");
    // F-ADDR (O-75): a .global address is the exact sum, never wrapped, and
    // one outside [0, 2^48) maps nothing; per lane, after F-ALIGN and before
    // F-RO, so where any lane has it, it is the instruction's cause (section
    // 12.5). addr-wrap: the sum taken modulo 2^48, so nothing faults.
    uint32_t bad = 0;
    for (unsigned l = 0; l != kLanes; ++l)
      if ((j.active >> l & 1u) && j.global && j.addr[l] >> ccv::kAddrBits && k_.brk != "addr-wrap")
        bad |= 1u << l;
    if (pbad) k_.hit("priv_fault");
    bad |= pbad;
    // F-SHARED (section 12.5): a .shared access with a byte past its CTA's
    // region, after F-ADDR, which no .shared access raises. ccv-sim bounds
    // no .shared access, so no kernel here can reach it yet.
    uint32_t sbad = 0;
    if (j.spm) {
      const auto sp = spm_.find(cta);
      const uint64_t size = sp == spm_.end() ? 0 : sp->second.second - sp->second.first + 1;
      for (unsigned l = 0; l != kLanes; ++l)
        if ((j.active >> l & 1u) && (j.pxfer ? 4u : j.bytes) + j.addr[l] > size) sbad |= 1u << l;
    }
    const uint32_t fl = bad ? bad : sbad;
    const uint32_t ro = fl ? 0u : roLanes(j, unsigned(get(mo.msg, c.ooe_miu, "cta_slot")));
    order_.erase(std::find(order_.begin(), order_.end(), tag));
    memop_.erase(tag);
    win_miss_.erase(tag);
    addr_.erase(a);
    if (fl) {
      // As F-RO's: no lane has any effect, and the completion is the fault,
      // with the lowest faulting lane's address in full (section 12.6).
      Bits m = cmpl(j);
      put(m, c.miu_ooe, "status", kCmplFault);
      put(m, c.miu_ooe, "cause", bad ? kFaultAddr : kFaultShared);
      put(m, c.miu_ooe, "lane_mask", fl);
      put(m, c.miu_ooe, "address", j.addr[__builtin_ctz(fl)]);
      // A load's completion never comes before the L1 contract's cycle (A-46,
      // V-44), a fault's included: OOE would have woken nothing on it, and
      // takes an early one for a broken contract.
      if (!j.store && j.due > now_) late_faults_.push_back({j.due, {j.memop_slot, m, j.tid}});
      else to_ooe_.push_back({j.memop_slot, m, j.tid});
      k_.hit(bad ? "addr_fault" : "shared_fault");
      return Start::kActed;
    }
    if (ro) {
      // F-RO: the store has no effect on any lane, so nothing waits for
      // retirement. The completion is the fault: its lanes, and the lowest
      // one's address (section 12.6). OOE takes it at retirement.
      Bits m = cmpl(j);
      put(m, c.miu_ooe, "status", kCmplFault);
      put(m, c.miu_ooe, "cause", kFaultRo);
      put(m, c.miu_ooe, "lane_mask", ro);
      put(m, c.miu_ooe, "address", j.addr[__builtin_ctz(ro)]);
      to_ooe_.push_back({j.memop_slot, m, j.tid});
      k_.hit("ro_fault");
      return Start::kActed;
    }
    if (j.atom) { atomRead(j, am); return Start::kActed; }
    if (j.store) {
      // Translated and checked; the write waits for retirement. A killed
      // warp's store that was already past killFree when the kill came (its
      // job in flight) ends here instead, as killFree's do: no retire comes
      // for it, and one that did is dropped (kill_store_). Control
      // kill-keeps-memops keeps it, as before.
      if ((killed_ >> (j.warp & 31) & 1u) && k_.brk != "kill-keeps-memops") {
        kill_store_.insert(robOf(tag));
        k_.hit("kill_free_store_late");
      } else {
        stores_[tag] = j;
      }
      to_ooe_.push_back({j.memop_slot, cmpl(j), j.tid});
      return Start::kActed;
    }
    if (j.global && j.active) eligibility(j, mo);
    if (safe_on_ && j.global && j.active) safe_.insert(j.tag);
    launch(j);
    return Start::kActed;
  }

  /// MA-4's eligibility for the L1-hit contract (MIU tab, MA's Phase 1
  /// draft; AR 356): a global load keeps it only if every active lane's
  /// line is its group's leader's, the access stays in one page, and its
  /// leaders' lookups meet no bank conflict (DCU's CCV_DCU_BANKS banks by
  /// the line address's low bits, [9:7] at 8; AR 364); a tag miss is not known from the address, and stays the
  /// contract's miss. The memop's F pipes split the warp into F groups of
  /// 32/F consecutive lanes, a group's leader its lowest active lane. A
  /// load that loses it is never an L1 hit, and A2 says so early: a no-hit
  /// on ccv_miu_ooe_cmpl_hint, payload at I + CCV_LAT_L1_NOHIT, on the
  /// memop's slot (OA 410, MA 56). no-nohit: none is sent, so l1_nohit is
  /// never reached.
  void eligibility(Job &j, const Memop &mo) {
    const Ch &c = ch();
    const unsigned pipes = unsigned(get(mo.msg, c.ooe_miu, "pipes"));
    const unsigned f = pipes ? unsigned(__builtin_popcount(pipes)) : 1u;
    const unsigned per = kLanes / f;
    const uint64_t page = j.addr[__builtin_ctz(j.active)] >> ccv::kLPageShift;
    std::vector<uint64_t> leads;
    bool ok = true;
    for (unsigned g = 0; g != f; ++g) {
      bool have = false;
      uint64_t lead = 0;
      for (unsigned l = g * per; l != (g + 1) * per; ++l) {
        if (!(j.active >> l & 1u)) continue;
        const uint64_t line = keyOf(j, l);
        if (j.addr[l] >> ccv::kLPageShift != page) ok = false;
        if (!have) {
          have = true;
          lead = line;
          if (std::find(leads.begin(), leads.end(), line) == leads.end()) leads.push_back(line);
        } else if (line != lead) {
          ok = false;
        }
      }
    }
    for (size_t a = 0; a != leads.size(); ++a)
      for (size_t b = a + 1; b != leads.size(); ++b)
        if ((leads[a] / kLine) % ccv::kDcuBanks == (leads[b] / kLine) % ccv::kDcuBanks) ok = false;
    if (ok) return;
    j.inelig = true;
    j.hit = false;
    k_.hit("l1_inelig");
    if (k_.brk == "no-nohit") return;
    const uint64_t issue = mo.at - crossing(c.ooe_miu);
    const uint64_t at = issue + ccv::prov::kLatL1Nohit - crossing(c.cmpl_hint);
    if (at <= now_) {   // MIU reached it too late to say so in time
      k_.hit("l1_nohit_drop");
      return;
    }
    Bits m = msgOf(c.cmpl_hint);
    put(m, c.cmpl_hint, "rs_idx", j.rs_idx);
    put(m, c.cmpl_hint, "rob_tag", robOf(j.tag));
    put(m, c.cmpl_hint, "no_hit", 1);
    hints_.push_back({at, {j.memop_slot, m, j.tid}, true, j.tag});
  }

  /// A .shared access's passes (TI's rev 230): each active lane, in
  /// ascending order, joins the first pass whose bank for it is free or
  /// already holds its word, so a pass is at most one word a bank and lanes
  /// naming one word share it. A store's bytes go in its pass by bank, the
  /// highest lane last, as ccv-sim writes them. Its lines stay as DCU's
  /// would be, keyed apart, and need no request: they mark it done.
  /// spm-one-pass: every lane in pass 0, a bank's last word taken for all.
  void formPasses(Job &j, const Bits &am) {
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!((j.active >> l) & 1u)) continue;
      const uint64_t w = j.paddr[l] / 4;
      const unsigned bank = unsigned(w % ccv::kSpmBanks);
      const uint16_t bw = uint16_t(w / ccv::kSpmBanks);
      size_t p = 0;
      if (k_.brk != "spm-one-pass")
        while (p != j.passes.size() && j.passes[p].used[bank] && j.passes[p].word[bank] != bw) ++p;
      if (p == j.passes.size()) j.passes.emplace_back();
      Job::Pass &ps = j.passes[p];
      ps.used[bank] = true;
      ps.word[bank] = bw;
      j.lane_pass[l] = uint8_t(p);
      const uint32_t v = j.store ? getLane(am, ch().rcu_miu, "store_data", l) : 0;
      for (unsigned b = 0; b != j.bytes; ++b) {
        const unsigned off = offOf(j, l) + b;
        if (j.store) ps.data[off] = uint8_t(v >> (8 * b));
        ps.mask[off] = true;
      }
    }
    j.next = j.back = unsigned(j.lines.size());
    if (j.passes.size() > 1) k_.hit("spm_conflict");
    k_.peak("spm_passes_peak", j.passes.size());
  }

  /// An atomic's read (AR-21), translated and checked: its pass, the lowest
  /// lane left of each address, read with ownership (DCU's AcquireData) and
  /// held until its write is acked. A later pass's read is the same memop
  /// again, re-issued by OOE; its lanes come from what is left.
  /// atom-one-pass: every lane left in one pass, so lanes naming one
  /// address all read the value before any of them writes.
  /// atom-descending: the highest lane of each address first, the order the
  /// ISA rules out; only atomf's rounding tells it apart.
  void atomRead(Job j, const Bits &am) {
    auto it = atom_.find(robOf(j.tag));
    if (it == atom_.end()) {
      Atom a;
      a.addr = j.addr;
      a.paddr = j.paddr;
      a.left = j.active;
      a.global = j.global;
      a.spm = j.spm;
      a.warp = j.warp;
      a.bytes = j.bytes;
      it = atom_.emplace(robOf(j.tag), a).first;
      k_.hit("atomic");
    }
    Atom &a = it->second;
    // atom-descending: the highest lane left of each address goes first.
    const bool desc = k_.brk == "atom-descending";
    uint32_t pass = 0;
    for (unsigned i = 0; i != kLanes; ++i) {
      const unsigned l = desc ? kLanes - 1 - i : i;
      if (!(a.left >> l & 1u)) continue;
      bool dup = false;
      for (unsigned m = 0; m != kLanes && k_.brk != "atom-one-pass"; ++m)
        dup = dup || (m != l && (pass >> m & 1u) &&
                      (j.spm ? j.paddr[m] == j.paddr[l] : j.addr[m] == j.addr[l]));
      if (!dup) pass |= 1u << l;
    }
    if (a.passes++) k_.hit("atomic_repass");
    a.pass = pass;
    j.active = pass;
    j.hit = false;   // never the L1 contract (A-46)
    j.lines.clear();
    a.held.clear();
    for (unsigned l = 0; l != kLanes; ++l)
      if (pass >> l & 1u) {
        const uint64_t line = keyOf(j, l);
        if (std::find(a.held.begin(), a.held.end(), line) == a.held.end()) {
          a.held.push_back(line);
          j.lines.push_back({line, {}, {}, uint16_t(j.lines.size())});
        }
      }
    if (j.spm) formPasses(j, am);
    launch(j);
  }

  /// An atomic's write (AR-21): the pass's new values, from A2 by RCU's
  /// store_data, to the lines its read holds, checked against ccv-sim's
  /// writes. Its ack completes it, with more while lanes are left.
  void atomWrite(unsigned tag) {
    const Ch &c = ch();
    const Memop mo = memop_[tag];
    const auto ad = addr_.find(tag);
    const Bits am = ad->second.msg;
    Job j;
    j.tag = tag;
    j.tid = ad->second.tid;
    order_.erase(std::find(order_.begin(), order_.end(), tag));
    memop_.erase(tag);
    addr_.erase(ad);
    j.memop_slot = mo.slot;
    j.addr_slot = 0;
    j.warp = unsigned(get(mo.msg, c.ooe_miu, "warp_id"));
    j.rs_idx = unsigned(get(mo.msg, c.ooe_miu, "rs_idx"));
    const auto st = atom_.find(robOf(tag));
    if (st == atom_.end()) {
      k_.fail("miu: rob tag %u's atomic write has no read before it", robOf(tag));
      return;
    }
    const Atom &a = st->second;
    j.store = true;
    j.atom = 3;
    j.hit = false;
    j.global = a.global;
    j.spm = a.spm;
    j.bytes = a.bytes;
    j.addr = a.addr;
    j.paddr = a.paddr;
    j.active = a.pass;
    std::map<uint64_t, size_t> at;
    const Record *r = rec(j.tid, "miu");
    for (unsigned l = 0; l != kLanes; ++l) {
      if (!(j.active >> l & 1u)) continue;
      const uint64_t line = keyOf(j, l);
      if (!at.count(line)) {
        at[line] = j.lines.size();
        j.lines.push_back({line, {}, {}, uint16_t(j.lines.size())});
      }
      LineReq &lr = j.lines[at[line]];
      const uint32_t v = getLane(am, c.rcu_miu, "store_data", l);
      for (unsigned b = 0; b != j.bytes; ++b) {
        lr.data[offOf(j, l) + b] = uint8_t(v >> (8 * b));
        lr.mask[offOf(j, l) + b] = true;
      }
      // The new value against ccv-sim's write of this lane.
      if (r)
        for (const MemAcc &w : r->mem)
          if (w.write && w.lane == l && w.val != v && !(killed_ >> (j.warp & 31) & 1u))
            k_.fail("miu: seq %llu lane %u atomic write %08x, oracle %08x",
                    (unsigned long long)r->seq, l, v, w.val);
    }
    if (j.spm) formPasses(j, am);
    k_.hit("atomic_write");
    launch(j);
  }

  /// An atomic write's ack: its completion, more while lanes are left, and
  /// its lines let go. atom-no-more: more never set, so one pass ends it.
  void atomDone(const Job &j) {
    const Ch &c = ch();
    Bits m = cmpl(j);
    const auto st = atom_.find(robOf(j.tag));
    bool more = false;
    if (st != atom_.end()) {
      st->second.left &= ~st->second.pass;
      st->second.held.clear();
      // A killed warp's atomic ends with this write (OA 436): no more passes.
      more = st->second.left != 0 && !(killed_ >> (st->second.warp & 31) & 1u);
      if (!more) atom_.erase(st);
    }
    put(m, c.miu_ooe, "more", more && k_.brk != "atom-no-more" ? 1 : 0);
    to_ooe_.push_back({j.memop_slot, m, j.tid});
  }

  void launch(Job j) {
    j.serial = ++serial_;
    j.started_at = now_;
    // A record from the start (MA-54): a global load already off the hit
    // path, MA-4's eligibility lost or its window line missing.
    j.rec = j.global && !j.store && !j.atom && (j.inelig || !j.hit);
    jobs_.push_back(std::move(j));
  }

  /// Whether an uncommitted store older than load `j`, of its warp, touches
  /// one of its lines.
  bool olderStore(const Job &j) const {
    const uint32_t ls = uidSeq(j.tid);
    for (const auto &st : stores_) {
      const uint32_t ss = uidSeq(st.second.tid);
      if (seqWarp(ss) != seqWarp(ls) || seqIndex(ss) >= seqIndex(ls)) continue;
      for (const LineReq &a : st.second.lines)
        for (const LineReq &b : j.lines)
          if (a.line == b.line) return true;
    }
    return false;
  }

  /// Whether a job in flight, any or only a store's write, touches one of
  /// `j`'s lines.
  bool inFlight(const Job &j, bool stores_only) const {
    for (const Job &f : jobs_)
      if (!stores_only || f.store)
        for (const LineReq &a : f.lines)
          for (const LineReq &b : j.lines)
            if (a.line == b.line) return true;
    return false;
  }

  /// The addresses and store data MIU computed from what it was SENT, against
  /// what ccv-sim says the instruction accessed.
  void check(const Job &j, const Bits &am) {
    const Record *r = rec(j.tid, "miu");
    if (!r) return;
    if (j.pxfer) {
      // One word per uop (TI-36): its address, and a store's data, which is
      // the predicate's 32 bits. The word it writes, merged, is checked at
      // the drain; the one a load reads, where it lands.
      const MemAcc *a = xferAcc(r, j.tid);
      if (!a || !j.active) {
        if (!a) k_.fail("miu: seq %llu uop %u has no predicate word in ccv-sim's record",
                        (unsigned long long)r->seq, unsigned(uidSub(j.tid)));
        return;
      }
      const uint64_t at = j.addr[__builtin_ctz(j.active)];
      if (a->addr != at || a->bytes != 4)
        k_.fail("miu: seq %llu uop %u address %llx, oracle %llx", (unsigned long long)r->seq,
                unsigned(uidSub(j.tid)), (unsigned long long)at, (unsigned long long)a->addr);
      if (j.store) {
        const unsigned p = r->xferPred(uidSub(j.tid));
        for (const RegVal &u : r->uses)
          if (u.pred && u.idx == p && u.p != j.pdata)
            k_.fail("miu: seq %llu P%u's word %08x, oracle %08x", (unsigned long long)r->seq, p,
                    j.pdata, u.p);
      }
      return;
    }
    if (j.atom) {
      // An atomic (AR-21): each lane's read and write at its address.
      uint32_t lanes = 0;
      for (const MemAcc &a : r->mem) {
        lanes |= 1u << a.lane;
        if (a.addr != j.addr[a.lane] || a.shared == j.global)
          k_.fail("miu: seq %llu lane %u atomic address %llx, oracle %llx",
                  (unsigned long long)r->seq, a.lane,
                  (unsigned long long)j.addr[a.lane], (unsigned long long)a.addr);
      }
      if (lanes != j.active)
        k_.fail("miu: seq %llu active_mask %08x, but ccv-sim's atomic touched lanes %08x",
                (unsigned long long)r->seq, j.active, lanes);
      return;
    }
    uint32_t lanes = 0;
    for (const MemAcc &a : r->mem) lanes |= 1u << a.lane;
    if (lanes != j.active || r->store != j.store) {
      k_.fail("miu: seq %llu active_mask %08x, but ccv-sim's %s touched lanes %08x",
              (unsigned long long)r->seq, j.active, r->store ? "store" : "load", lanes);
      return;
    }
    for (const MemAcc &a : r->mem) {
      if (a.addr != j.addr[a.lane] || a.shared == j.global)
        k_.fail("miu: seq %llu lane %u address %llx, oracle %llx",
                (unsigned long long)r->seq, a.lane,
                (unsigned long long)j.addr[a.lane], (unsigned long long)a.addr);
      else if (a.bytes != j.bytes)
        k_.fail("miu: seq %llu lane %u moves %u bytes, oracle %u", (unsigned long long)r->seq,
                a.lane, j.bytes, a.bytes);
      // A narrow store sends its register's row; only its element is data.
      const uint32_t bm = j.bytes == 4 ? ~0u : (1u << (8 * j.bytes)) - 1;
      if (j.store && r->kind != "fault" &&
          (getLane(am, ch().rcu_miu, "store_data", a.lane) & bm) != (a.val & bm))
        k_.fail("miu: seq %llu lane %u store data %08x, oracle %08x",
                (unsigned long long)r->seq, a.lane,
                getLane(am, ch().rcu_miu, "store_data", a.lane) & bm, a.val & bm);
    }
  }

  Bits cmpl(const Job &j) {
    const Ch &c = ch();
    Bits m = msgOf(c.miu_ooe);
    put(m, c.miu_ooe, "rob_tag", robOf(j.tag));
    put(m, c.miu_ooe, "done_row", cmpl_row_[j.tag]);   // the memop's row (OI-85)
    // The RS entry, echoed from the memop as phys_dst is to RCU, so MIU holds
    // no table of it and OOE wakes the entry with no lookup (OA-23).
    put(m, c.miu_ooe, "rs_idx", k_.brk == "rs-echo" ? j.rs_idx ^ 1u : j.rs_idx);
    put(m, c.miu_ooe, "lane_mask", j.active);
    for (unsigned l = 0; l != kLanes; ++l)
      if ((j.active >> l) & 1u) { put(m, c.miu_ooe, "address", j.addr[l]); break; }
    put(m, c.miu_ooe, "mlc_miss", j.mlc_miss ? 1 : 0);
    return m;
  }

  /// A whole crossing of a channel: CCV_LAT_HOP plus its repeater stages and
  /// a flopped receiving end's cycle, bnd_rx (AR's revs 300 and 301).
  static unsigned crossing(unsigned chan) {
    for (const ChanInst &ci : kChanInsts)
      if (ci.chan == chan) return kLatHop + ci.stages + ci.bnd_rx;
    return kLatHop;
  }

  void advance() {
    const Ch &c = ch();
    const unsigned rate = kChans[c.miu_dcu].rate;
    // Up to one line request per DCU slot per cycle, the oldest job's first,
    // but a just-started one-line global load first of all (TI-440): its
    // one lookup can still meet the L1 contract, which an older gather's
    // remaining lines cannot.
    bool want = false;
    for (const Job &j : jobs_) want = want || j.next != j.lines.size();
    if (want && !ids_.any()) k_.hit("dcu_id_wait");
    std::vector<Job *> order;
    for (Job &j : jobs_)
      if (j.global && !j.store && j.lines.size() == 1 && j.next == 0) order.push_back(&j);
    for (Job &j : jobs_)
      if (std::find(order.begin(), order.end(), &j) == order.end()) order.push_back(&j);
    unsigned s = 0;
    // MA-25: what this cycle's held requests block for younger ones.
    std::set<uint64_t> held_lines;
    std::set<unsigned> held_store_banks;
    for (Job *jp : order)
    for (Job &job_ = *jp; s != rate && job_.next != job_.lines.size(); ++s) {
      if (!can(c.miu_dcu, s) || !ids_.any()) continue;
      if (lookupHeld()) break;                                  // slot_guar (MI-141)
      {
        const LineReq &pk = job_.lines[job_.next];
        const bool st = job_.store && job_.rmw != 1;
        const unsigned b = dcuBankOf(pk.line);
        const std::pair<uint64_t, size_t> key{job_.serial, job_.next};
        if (held_lines.count(pk.line) || (st && held_store_banks.count(b)) || !bankCan(b, st)) {
          held_lines.insert(pk.line);
          if (st) held_store_banks.insert(b);
          bank_held_.insert(key);
          k_.hit("credit_hold");
          break;   // this job waits; a younger one may take the slot for another line or bank
        }
        if (bank_held_.erase(key)) k_.hit("credit_hold_then_sent");
        bankTake(b, st);
      }
      const LineReq &lr = job_.lines[job_.next++];
      Bits r = msgOf(c.miu_dcu);
      const unsigned id = ids_.take();
      put(r, c.miu_dcu, "req_id", id);
      k_.peak("rd_miu_ids_peak", ids_.inUse());
      k_.cover["rd_miu_ids_cap"] = ids_.cap();
      put(r, c.miu_dcu, "phys_addr", lr.line);
      putIndexLead(r, lr.line);
      put(r, c.miu_dcu, "size", kSizeLine);
      const bool wr = job_.store && job_.rmw != 1;   // a drain's read first
      put(r, c.miu_dcu, "coh_op", wr ? kCohWrite : job_.atom == 1 ? kCohAcquireData : kCohRead);
      if (wr) {
        putLine(r, field(c.miu_dcu, "write_data").lsb, lr.data);
        const uint32_t mlsb = field(c.miu_dcu, "byte_mask").lsb;
        for (unsigned k = 0; k != kLine; ++k) r.setBit(mlsb + k, lr.mask[k]);
      }
      const uint64_t tid =
          makeUid(IdClass::kTxn, uidSeq(job_.tid), lr.sub, /*owned=*/true);
      send(c.miu_dcu, s, r, tid);
      outstanding_[id] = {job_.serial, lr.line};
      if (job_.next == job_.lines.size()) job_.sent_at = now_;
      // A first pass lost (MA-54, as the MIU model's loseFirstPass): a line
      // of a global load not sent in the cycle it started takes a record.
      if (job_.global && now_ != job_.started_at) job_.rec = true;
      // MA-54's witness (MA rev 315), from what this send sees, not from
      // freeAt: this is the last line, so the last pass launches now and
      // its A2 is two cycles on; a record is free then, a load without one
      // under the L1 contract not until the cycle after its due one.
      if (job_.next == job_.lines.size()) {
        const uint64_t past_a2 = now_ + 2;
        const bool contract_holds = job_.global && !job_.rec;
        job_.expect_free = contract_holds && job_.due >= past_a2 ? job_.due + 1 : past_a2;
      }
      // memop-credit-early: an entry-holding load's credit goes back at its
      // first pass's launch (its first line's send), at least kPastA2 cycles
      // before freeAt, while the entry stays held to its right cycle: OOE
      // then sends more memops on the slot than MIU has entries for. A
      // credit a cycle before freeAt reaches OOE too late for any memop it
      // pays for to land while the entry is still held (vadd4 stays at 10),
      // so this check cannot see it; the first launch is the earliest point
      // MA-54's rule could be misread to (the free at the send, MA-50).
      if (k_.brk == "memop-credit-early" && job_.next == 1 && earlyFree(job_) &&
          !job_.freed && cred_early_.insert(job_.tid).second)
        release(c.ooe_miu, job_.memop_slot);
      k_.hit("dcu_lookups");
      if (job_.frame) k_.hit("frame_lookups");
    }
    // Up to one pass per SPM slot per cycle, likewise.
    const unsigned srate = kChans[c.miu_spm].rate;
    unsigned ss = 0;
    for (Job &jb : jobs_)
      for (; ss != srate && jb.pnext != jb.passes.size(); ++ss) {
        if (!can(c.miu_spm, ss) || !spm_ids_.any()) continue;
        const unsigned p = jb.pnext++;
        const Job::Pass &ps = jb.passes[p];
        Bits r = msgOf(c.miu_spm);
        const unsigned id = spm_ids_.take();
        put(r, c.miu_spm, "req_id", id);
        const uint32_t alsb = field(c.miu_spm, "bank_addr").lsb;
        for (unsigned b = 0; b != ccv::kSpmBanks; ++b)
          r.set(alsb + ccv::kWSpmWord * b, ccv::kWSpmWord, ps.word[b]);
        putLine(r, field(c.miu_spm, "write_data").lsb, ps.data);
        const uint32_t mlsb = field(c.miu_spm, "byte_mask").lsb;
        for (unsigned k = 0; k != kLine; ++k) r.setBit(mlsb + k, ps.mask[k]);
        put(r, c.miu_spm, "spm_op", jb.store ? kSpmWrite : kSpmRead);
        send(c.miu_spm, ss, r, makeUid(IdClass::kTxn, uidSeq(jb.tid), p, /*owned=*/true));
        spm_out_[id] = {jb.serial, p};
        k_.hit("spm_pass");
      }
    for (auto it = jobs_.begin(); it != jobs_.end();) {
      if (it->back != it->lines.size() || it->pback != it->passes.size()) { ++it; continue; }
      // A hinted load the kill supplied keeps its promise's cycle (OA-23).
      if (it->moot && it->promised && now_ < it->promised) { ++it; continue; }
      if (it->rmw == 1) { merge(*it); ++it; continue; }
      if (!it->store) complete(*it);
      else if (it->atom == 3) atomDone(*it);
      it = jobs_.erase(it);
    }
  }

  /// A predicate store's drain, its line read: the word merged under its
  /// mask, new = (old & ~m) | (d & m), and held to ccv-sim's; then written.
  /// m is active_mask, the issue mask (st.pred has no guard). The line stays
  /// in flight from the read to the write, so nothing reaches it between.
  /// stpred-whole-word: every lane's bit stored, the group's or not.
  void merge(Job &j) {
    LineReq &lr = j.lines[0];
    const uint64_t a = j.addr[__builtin_ctz(j.active)];
    const unsigned off = unsigned(a % kLine);
    const Line &old_line = j.got.at(lr.line);
    uint32_t old = 0;
    for (unsigned b = 0; b != 4; ++b) old |= uint32_t(old_line[off + b]) << (8 * b);
    const uint32_t m = k_.brk == "stpred-whole-word" ? ~0u : j.active;
    const uint32_t v = (old & ~m) | (j.pdata & m);
    // From a core-fatal UE on (DI-98, MA rev 343) memory is no longer the
    // program's: a store acked but never merged is the error itself, so the
    // data checks against ccv-sim stop. Checks only, never a decision.
    if (const MemAcc *o = k_.mce_raised ? nullptr : xferAcc(rec(j.tid, "miu"), j.tid))
      if (o->val != v)
        k_.fail("miu: seq %llu P%u merged %08x into %llx, oracle %08x",
                (unsigned long long)uidSeq(j.tid),
                rec(j.tid, "miu")->xferPred(uidSub(j.tid)), v, (unsigned long long)a, o->val);
    for (unsigned b = 0; b != 4; ++b) {
      lr.data[off + b] = uint8_t(v >> (8 * b));
      lr.mask[off + b] = true;
    }
    k_.hit("pred_merge");
    j.rmw = 2;
    j.next = j.back = 0;
    j.got.clear();
  }

  /// A load with every line back: its data to RCU and its completion to OOE,
  /// at the L1 contract if every line hit in time, else as a miss.
  void complete(const Job &job_) {
    const Ch &c = ch();
    {
      Bits d = msgOf(c.miu_rcu);
      put(d, c.miu_rcu, "rob_tag", robOf(job_.tag));
      put(d, c.miu_rcu, "active_mask", job_.active);
      put(d, c.miu_rcu, "phys_dst",
          job_.phys_dst + (k_.brk == "corrupt-echo" && uidSeq(job_.tid) == 12 ? 1u : 0u));
      put(d, c.miu_rcu, "dst_pos", job_.dst_pos);
      put(d, c.miu_rcu, "dst_width", job_.chw);
      put(d, c.miu_rcu, "phys_pred", job_.phys_pred);
      put(d, c.miu_rcu, "pred_we", 0);          // a load writes no predicate
      // A killed warp's line the kill supplied holds no data: nothing to
      // hold to ccv-sim's.
      const Record *r = job_.moot ? nullptr : rec(job_.tid, "miu");
      if (job_.pxfer && job_.active) {
        // A predicate load (TI-36): its word is the predicate, lane i's bit
        // for lane i, written by RCU under active_mask (O-62), the copy op
        // writing the rest. No GPR: phys_dst is the zero register.
        // ldpred-whole-word: every lane's bit written, the group's or not.
        const uint64_t a = job_.addr[__builtin_ctz(job_.active)];
        const Line &ln = job_.got.at(a / kLine * kLine);
        uint32_t v = 0;
        for (unsigned b = 0; b != 4; ++b) v |= uint32_t(ln[a % kLine + b]) << (8 * b);
        if (const MemAcc *o = k_.mce_raised ? nullptr : xferAcc(r, job_.tid))   // DI-98
          if (o->val != v)
            loadFail(job_, "miu: seq %llu P%u loaded %08x from %llx, oracle %08x",
                     (unsigned long long)uidSeq(job_.tid), r->xferPred(uidSub(job_.tid)), v,
                     (unsigned long long)a, o->val);
        put(d, c.miu_rcu, "pred_we", 1);
        put(d, c.miu_rcu, "pred_result", v);
        put(d, c.miu_rcu, "phys_dst", ccv::prov::kPhysZero);   // no GPR: RCU writes none
        if (k_.brk == "ldpred-whole-word") put(d, c.miu_rcu, "active_mask", ~0u);
      }
      for (unsigned l = 0; l != kLanes && !job_.pxfer; ++l) {
        if (!((job_.active >> l) & 1u)) continue;
        const Line &ln = job_.got.at(k_.brk == "one-line" ? job_.lines[0].line : keyOf(job_, l));
        const unsigned off = offOf(job_, l);
        uint32_t v = 0;
        for (unsigned b = 0; b != job_.bytes; ++b) v |= uint32_t(ln[off + b]) << (8 * b);
        // What came back from memory, against what ccv-sim loaded.
        if (r && !k_.mce_raised)   // DI-98: none past a core-fatal UE
          for (const MemAcc &a : r->mem)
            if (a.lane == l && !a.write && a.val != v && !k_.crossLaneRead(job_.tid, l, a.addr))
              loadFail(job_, "miu: seq %llu lane %u loaded %08x, oracle %08x",
                       (unsigned long long)r->seq, l, v, a.val);
        // A sized load is zero- or sign-filled to rdata's width (O-80; MIU
        // spec rev 38), which RCU writes at dst_width as ever.
        if (job_.bytes != 4 && job_.xsigned && (v >> (8 * job_.bytes - 1) & 1u))
          v |= ~0u << (8 * job_.bytes);
        v &= elemMask(job_.chw);
        if (k_.brk == "corrupt-load" && r && r->seq == 13 && l == 5) v ^= 1;
        putLane(d, c.miu_rcu, "load_data", l, v);
      }
      if (job_.promised) {
        // Hinted: the completion and its data leave now, on the credits held
        // back for them, or the promise is broken and the bank says so.
        --resv_[{c.miu_ooe, job_.memop_slot}];
        --resv_[{c.miu_rcu, job_.addr_slot}];
        if (now_ != job_.promised)
          k_.fail("miu: rob tag %u's hinted completion due at cycle %llu is ready at %llu",
                  job_.tag, (unsigned long long)job_.promised, (unsigned long long)now_);
        if (k_.brk == "late-cmpl") {
          // The hinted completion a cycle after its promise, with its data.
          timed_.push_back({now_ + 1, {job_.addr_slot, d, job_.tid},
                            {job_.memop_slot, cmpl(job_), job_.tid}});
        } else if (now_ == job_.promised && can(c.miu_ooe, job_.memop_slot) &&
                   can(c.miu_rcu, job_.addr_slot)) {
          sendCmpl(job_.memop_slot, cmpl(job_), job_.tid);
          send(c.miu_rcu, job_.addr_slot, d, job_.tid);
        } else {
          to_rcu_.push_back({job_.addr_slot, d, job_.tid});
          to_ooe_.push_back({job_.memop_slot, cmpl(job_), job_.tid});
        }
      } else if (job_.hit && job_.global && now_ + ccv::prov::kLatL1Ecc <= job_.due) {
        // Queued for the data's cycle, CCV_LAT_L1_ECC ahead of the
        // completion's contract (AR 368).
        timed_.push_back({job_.due - ccv::prov::kLatL1Ecc, {job_.addr_slot, d, job_.tid},
                          {job_.memop_slot, cmpl(job_), job_.tid}});
      } else if (job_.inelig && now_ <= job_.due) {
        // An ineligible load completes past the contract's cycle, never on
        // or before it (MA-4: no completion at H+7; A-46, V-44).
        held_.push_back({job_.due + 1, {job_.addr_slot, d, job_.tid},
                         {job_.memop_slot, cmpl(job_), job_.tid}});
      } else {
        if (job_.hit) k_.hit("l1_late");
        to_rcu_.push_back({job_.addr_slot, d, job_.tid});
        // Past the data's cycle but not the completion's (CCV_LAT_L1_ECC
        // apart): the completion still goes past the contract, or OOE takes
        // it for a hit whose dependants read the register before the data.
        if (job_.global && now_ <= job_.due)
          late_faults_.push_back({job_.due + 1, {job_.memop_slot, cmpl(job_), job_.tid}});
        else
          to_ooe_.push_back({job_.memop_slot, cmpl(job_), job_.tid});
      }
    }
  }

  bool busy() const override {
    return !jobs_.empty() || !late_faults_.empty() || !held_.empty() || !order_.empty() || !stores_.empty() || !timed_.empty() || !ue_pending_.empty() || !ce_pending_.empty() || !addr_wait_.empty() ||
           !hints_.empty() || !orphan_.empty() || !to_rau_.empty() ||
           !spm_out_.empty() || !spm_orphan_.empty() ||
           !committed_.empty() || !to_rcu_.empty() || !to_ooe_.empty() ||
           !to_dcu_.empty() || !to_fet_.empty();
  }
};

// ---- LANE: one of 32; operands in, oracle result out ------------------------------

// Sectioned lanes (OI-28 to OI-31, TI-9): ccv_rcu_lane_ops is one message a
// cycle, and up to four ops share it, each in its own sections. The
// per-section fields pack section 0 at the LSBs. The per-port ones
// (sec_opnd_pos, sec_opnd_width, operand_byp) pack a section's four ports
// together, the three operands then merge_data, so entry k * kBypOperands + i
// is section k's port i. sec_owner names, per section, the lead section of
// the op holding it (TI-10). The S1 stubs model full-width ops only: one op
// a message, holding every section, owned by S0.
constexpr unsigned kBypOperands = ccv::prelim::kOperandsPerLane + 1;
constexpr unsigned kBypMerge = ccv::prelim::kOperandsPerLane;
constexpr unsigned clog2c(unsigned x) { return x <= 1 ? 0 : 1 + clog2c((x + 1) / 2); }
/// The lane-local bypass select (A-59, TI-8): LSB first, forward, the
/// producer's lead section, and its slot: its age less its class's forward
/// point (laneFwdPoint; RA-285).
constexpr unsigned kBypSecBits = clog2c(kSecs);
static_assert(ccv::prov::kWLaneBypSel == 1 + kBypSecBits + ccv::prov::kWLaneBypAge,
              "operand_byp's layout is forward, lead section, age");
constexpr unsigned kAllSecs = (1u << kSecs) - 1;

/// Entry `k`, `w` bits wide, of a per-section (or per-section-per-port) field.
inline unsigned getSec(const Bits &b, unsigned chan, const char *f, unsigned k, unsigned w) {
  return unsigned(b.get(field(chan, f).lsb + w * k, w));
}
inline void putSec(Bits &b, unsigned chan, const char *f, unsigned k, unsigned w, unsigned v) {
  b.set(field(chan, f).lsb + w * k, w, v);
}

class Lane : public Stub {
public:
  Lane(int inst, Kernel &k) : Stub(inst, k), lane_(kBlkInsts[inst].index) {}
  const char *kind() const override { return "lane"; }

private:
  /// The lane pipeline: a result leaves kPipe cycles after its operands
  /// arrive, so it lands in RCU's PRF CCV_LAT_LANE - 1 cycles after RCU took
  /// the issue: the cycle before a dependant woken at the full latency reads
  /// it (V-35). Stages and a flopped receiving end (bnd_rx) on either lane
  /// channel add to CCV_LAT_LANE, not here: the slot builds them.
  static constexpr unsigned kPipe = ccv::prov::kLatLaneBase - 1 - 2 * kLatHop;
  static_assert(ccv::prov::kLatLaneBase >= 1 + 2 * kLatHop, "no room for the lane pipeline");
  static_assert(ccv::prov::kLatLaneByp >= kPipe && ccv::prov::kLatLaneIntByp >= kPipe,
                "a dependant at a forward point would arrive before its producer's result");
  /// An SFU op's pipeline: CCV_LAT_SFU - CCV_LAT_LANE cycles longer, the
  /// link terms the same on both (RA's rev 95: LANE 7, SFU 12).
  static constexpr unsigned kPipeSfu = kPipe + ccv::prov::kLatSfu - ccv::prov::kLatLane;
  static_assert(ccv::prov::kLatSfu >= ccv::prov::kLatLane, "SFU is no faster than a lane op");

  struct Out { Bits msg; uint64_t tid, at; };
  /// This lane's results by arrival cycle, with the lead section of the op
  /// that held each section (-1: none): what its bypass mux can forward,
  /// kept until RCU's register file holds them (A-59).
  struct Res { uint64_t at; std::array<int, kSecs> lead; uint32_t v; unsigned origin; };

  unsigned lane_;
  std::deque<Out> q_;
  std::deque<Res> hist_;
  bool sfu_stray_ = false;   ///< sfu-valid-stray: sent its one stray SFU result

  /// Port i, or merge_data for kBypMerge, section by section: the byte RCU
  /// read or, with that section's operand_byp select set, the byte this lane
  /// computed for the op the select names by lead section, `age` cycles
  /// before this message arrived.
  uint32_t operand(const Receiver::Msg &m, unsigned i, uint64_t seq) {
    const Ch &c = ch();
    uint32_t v = i == kBypMerge
                     ? uint32_t(get(m.payload, c.rcu_lane, "merge_data"))
                     : uint32_t(m.payload.get(field(c.rcu_lane, "operand").lsb + 32 * i, 32));
    for (unsigned k = 0; k != kSecs; ++k) {
      const unsigned sel = getSec(m.payload, c.rcu_lane, "operand_byp", k * kBypOperands + i,
                                  ccv::prov::kWLaneBypSel);
      if (!(sel & 1u)) continue;
      const unsigned lead = (sel >> 1) & ((1u << kBypSecBits) - 1);
      // The slot is the age less the producer's own forward point, so each
      // result in the history answers it at its own age.
      const unsigned slot = sel >> (1 + kBypSecBits);
      const Res *h = nullptr;
      unsigned named = 0;
      for (const Res &r : hist_)
        if (r.at + slot + r.origin == now_ && r.lead[k] == int(lead)) h = &r, ++named;
      if (named > 1) {
        k_.fail("lane %u: seq %llu operand %u section %u's select (lead %u, slot %u) names "
                "%u results", lane_, (unsigned long long)seq, i, k, lead, slot, named);
        continue;
      }
      if (!h) {
        k_.fail("lane %u: seq %llu operand %u section %u forwards the op led by section %u "
                "from slot %u, where nothing arrived",
                lane_, (unsigned long long)seq, i, k, lead, slot);
        continue;
      }
      const uint32_t byte = 0xffu << (8 * k);
      v = (v & ~byte) | (h->v & byte);
    }
    return v;
  }

  void work() override {
    const Ch &c = ch();
    while (!hist_.empty() && hist_.front().at + ccv::prov::kLatLane <= now_) hist_.pop_front();
    while (has(c.rcu_lane, 0, lane_)) {
      Receiver::Msg m = take(c.rcu_lane, 0, lane_);
      Bits r = msgOf(c.lane_rcu);
      const unsigned en = unsigned(get(m.payload, c.rcu_lane, "section_en"));
      const unsigned own = unsigned(get(m.payload, c.rcu_lane, "sec_owner"));
      Res h{now_, {}, 0, ccv::prov::kLatLaneByp};
      h.lead.fill(-1);
      if (en != kAllSecs || own != 0) {
        k_.fail("lane %u: sections %x owned %02x; only a full-width op is modelled in the S1 "
                "stubs", lane_, en, own);
      } else {
        h.lead.fill(0);
        execute(m, r);
        // Every section the op held has its result here; a full-width op's
        // predicate out rides on its lead section.
        put(r, c.lane_rcu, "sec_valid", en);
      }
      const unsigned opc = getSec(m.payload, c.rcu_lane, "sec_opcode", 0, ccv::prelim::kWOpcode);
      const OpInfo *op = opByCode(opc);
      h.origin = laneSlotOrigin(op);
      // An SFU op (lat_class 4; OI-145 (3), RI-51): its value rides out as
      // sfu_result, with sfu_valid, at CCV_LAT_SFU - 1 after RCU took the
      // issue, never as a lane result: no sec_valid, no lane bypass from it
      // (RCU's model, rcu_core.cpp). sfu-at-lane-lat sends it at the lane's
      // latency instead, which RCU must refuse.
      if (op && op->byp == int(kBypSfu) && opc != kOpCopy) {
        Bits sr = msgOf(c.lane_rcu);
        put(sr, c.lane_rcu, "sfu_valid", 1u);
        put(sr, c.lane_rcu, "sfu_result", uint32_t(get(r, c.lane_rcu, "result")));
        put(sr, c.lane_rcu, "sec_valid", 0u);
        enqueue(sr, m.tid, now_ + (k_.brk == "sfu-at-lane-lat" ? kPipe : kPipeSfu), true);
        continue;
      }
      // sfu-valid-stray: lane 3's first lane message carries an SFU result
      // for no SFU op in flight.
      const bool stray = k_.brk == "sfu-valid-stray" && lane_ == 3 && !sfu_stray_;
      put(r, c.lane_rcu, "sfu_valid", stray ? 1u : 0u);
      put(r, c.lane_rcu, "sfu_result", stray ? 0x5f0e5f0eu : 0u);
      sfu_stray_ = sfu_stray_ || stray;
      h.v = uint32_t(get(r, c.lane_rcu, "result"));
      // The copy-only op writes only inactive lanes and is never a producer.
      if (opc != kOpCopy) hist_.push_back(h);
      enqueue(r, m.tid, now_ + kPipe, false);
    }
    if (!q_.empty() && q_.front().at <= now_ && can(c.lane_rcu, 0, lane_)) {
      send(c.lane_rcu, 0, q_.front().msg, q_.front().tid, lane_);
      q_.pop_front();
    }
    // Coverage only (RI-57, TI 452): the lanes' results still to send, read
    // by RAU's kill_lane bin; no block decides anything on it.
    // Written to this cycle's parity slot only; RAU reads last cycle's.
    const unsigned par = unsigned(now_ & 1);
    k_.lane_inflight_at[par] += q_.size();
    k_.lane_inflight_at[par] -= counted_[par];
    counted_[par] = q_.size();
  }
  size_t counted_[2] = {0, 0};   ///< this lane's share of each parity slot
  /// One message per cycle at most: an SFU result due the cycle a lane
  /// result is rides in the same message (RCU takes both from it).
  void enqueue(Bits msg, uint64_t tid, uint64_t at, bool sfu) {
    const Ch &c = ch();
    auto it = q_.begin();
    while (it != q_.end() && it->at < at) ++it;
    if (it != q_.end() && it->at == at) {
      if (sfu) {
        put(it->msg, c.lane_rcu, "sfu_valid", 1u);
        put(it->msg, c.lane_rcu, "sfu_result", uint32_t(get(msg, c.lane_rcu, "sfu_result")));
      } else {
        put(msg, c.lane_rcu, "sfu_valid", 1u);
        put(msg, c.lane_rcu, "sfu_result", uint32_t(get(it->msg, c.lane_rcu, "sfu_result")));
        it->msg = msg;
        it->tid = tid;
      }
      return;
    }
    q_.insert(it, {msg, tid, at});
  }
  bool busy() const override { return !q_.empty(); }

  /// A full-width op: one opcode, one enable and one predicate-as-data, the
  /// same in every section, and each operand a 32-bit register at position 0.
  void execute(const Receiver::Msg &m, Bits &r) {
    const Ch &c = ch();
    const unsigned opc = getSec(m.payload, c.rcu_lane, "sec_opcode", 0, ccv::prelim::kWOpcode);
    const unsigned pb = unsigned(get(m.payload, c.rcu_lane, "sec_pred_bit"));
    const unsigned pdv = unsigned(get(m.payload, c.rcu_lane, "sec_pred_data"));
    bool uniform = (pb == 0 || pb == kAllSecs) && (pdv == 0 || pdv == kAllSecs);
    for (unsigned k = 1; k != kSecs; ++k)
      uniform = uniform &&
                getSec(m.payload, c.rcu_lane, "sec_opcode", k, ccv::prelim::kWOpcode) == opc;
    // A narrow operand or destination is a full row at position 0 (AR-24's
    // interim): its width code is semantics, and the result ccv-sim's.
    for (unsigned i = 0; i != kBypOperands; ++i)
      uniform = uniform && getSec(m.payload, c.rcu_lane, "sec_opnd_pos", i, ccv::kWPhysPos) == 0;
    uniform = uniform && getSec(m.payload, c.rcu_lane, "sec_dst_pos", 0, ccv::kWPhysPos) == 0;
    if (!uniform) {
      k_.fail("lane %u: a full-width op whose sections, operands or destination disagree",
              lane_);
      return;
    }
    // The enable arrived with valid, a cycle ahead of the operands (the
    // channel's lead fields, Q-40). A lane it switches off does nothing:
    // it never captures its operands, never computes, and drives no result
    // -- modelled as poison on its outputs, so a receiver that wrote back a
    // masked-off lane would be caught by the final compare.
    const bool on = pb != 0;
    if (opc == kOpCopy) {
      copy(m, r, on);
      return;
    }
    const Record *rc = rec(m.tid, "lane");
    if (!rc) return;
    const std::string at = "lane " + std::to_string(lane_);
    k_.executing(at, m.tid);
    const OpInfo *op = opByCode(opc);
    if (op && execRcu(op))
      k_.fail("lane %u: %s reached a lane; it executes in RCU", lane_, op->name);
    if (op && !perLaneInput(op, *rc))
      k_.fail("lane %u: %s has no per-lane input; RCU executes it (Q-32)", lane_, op->name);
    if (!op || rc->op != op->name)
      k_.fail("lane %u: seq %llu opcode is not %s", lane_, (unsigned long long)rc->seq,
              rc->op.c_str());
    // An atomic's lane op, A2 (AR-21; IS-21): N from T, the old word A1
    // read, and rs, by the atomic's operation (ISA section 3, Format M).
    // ccv-sim records only the old values, so N is the lane's own; MIU holds
    // what A3 writes to ccv-sim's write. Each pass re-executes it.
    if (op && op->cls == kAtomic) {
      atomLane(m, r, op, *rc, on, at);
      return;
    }
    // Operands: what RCU read out of its register file, each against the
    // record's value of the register it names (srcRegs: folded repeats,
    // listed-but-unread fields; AR-24). A register the record lists no use
    // of (chwidth.multi's) is not checked.
    bool g_ok = true;
    const unsigned sub = uidSub(m.tid);
    const std::vector<unsigned> g = op ? srcRegs(op, *rc, sub, g_ok) : std::vector<unsigned>{};
    auto useOf = [&](unsigned idx) -> const RegVal * {
      for (const RegVal *u : rc->gprUses()) if (u->idx == idx) return u;
      return nullptr;
    };
    // Each is compared within its register's width, the record's, and its
    // width code is held to it (AR-24 (d)): ccv-sim keeps the bits above a
    // narrow element as the slice last held them, and the row holds zeros.
    for (size_t i = 0; on && i != g.size() && i < 3; ++i) {
      const RegVal *u = useOf(g[i]);
      if (!u) continue;
      const unsigned w = rc->widthOf(u->idx);
      const unsigned ow = getSec(m.payload, c.rcu_lane, "sec_opnd_width", unsigned(i), ccv::kWChwidth);
      if (ow != w)
        k_.failHeld(at, m.tid, "lane %u: seq %llu operand %zu (R%u) at width code %u, the record's %u",
                    lane_, (unsigned long long)rc->seq, i, u->idx, ow, w);
      const uint32_t em = elemMask(w);
      const uint32_t got = operand(m, unsigned(i), rc->seq);
      if ((got & em) != (u->v[lane_] & em))
        k_.failHeld(at, m.tid, "lane %u: seq %llu operand %zu (R%u) %08x, oracle %08x", lane_,
                    (unsigned long long)rc->seq, i, u->idx, got & em, u->v[lane_] & em);
    }
    // A chwidth's destination is its register (uop k of chwidth.multi: the
    // mask's k-th), and its def is that register's, if the value changed.
    const RegVal *gdef = op && op->chw ? rc->gprDefOf(g.empty() ? 0u : g[0]) : rc->gprDef();
    // An immediate RCU substituted into its operand slot. srd's is
    // identity from OOE rather than the encoded selector, and its
    // check is the lane's own result check below.
    if (on && op && op->alu_imm >= 0 && op->srd_sel < 0 && size_t(op->alu_imm) < rc->imms.size()) {
      const uint32_t got = uint32_t(
          m.payload.get(field(c.rcu_lane, "operand").lsb + 32 * unsigned(op->imm_slot), 32));
      if (got != uint32_t(rc->imms[op->alu_imm]))
        k_.fail("lane %u: seq %llu immediate operand %08x, oracle %08x", lane_,
                (unsigned long long)rc->seq, got, uint32_t(rc->imms[op->alu_imm]));
    }
    // sec_pred_bit is this lane's enable: in the issue group AND past the
    // guard. Without a guard it is the issue mask alone.
    bool want = (rc->mask >> lane_) & 1u;
    if (op && op->guard)
      if (const RegVal *p = rc->predUse()) {
        const bool neg = !rc->quals.empty() && ((rc->quals[0] >> 2) & 1);
        want = want && ((((p->p >> lane_) & 1u) != 0) != neg);
      }
    if (on != want)
      k_.failHeld(at, m.tid, "lane %u: seq %llu pred_bit is not issue mask AND guard", lane_,
                  (unsigned long long)rc->seq);
    // The result: what ccv-sim computed (the "what", §1) -- except srd's,
    // which the lane computes: the immediate RCU substituted, with the
    // lane's hardwired index ORed in for %ctatid. OOE's identity, not the
    // oracle, supplies the value.
    if (!on) {
      // Switched off: no compute; the result is the old destination RCU
      // carried here (A-33, A-44). The oracle's post-state for an inactive
      // lane IS its old value, so the merge is checked here.
      const uint32_t md = operand(m, kBypMerge, rc->seq);
      put(r, c.lane_rcu, "result", md);
      if (const RegVal *d = gdef) {
        const uint32_t em = elemMask(rc->widthOf(d->idx));
        if ((md & em) != (d->v[lane_] & em))
          k_.failHeld(at, m.tid, "lane %u: seq %llu merge_data %08x, but R%u keeps %08x", lane_,
                      (unsigned long long)rc->seq, md & em, d->idx, d->v[lane_] & em);
      }
      // sec_pred_out is don't-care here (RCU merges predicates): poison.
      if (const RegVal *d = rc->predDef())
        put(r, c.lane_rcu, "sec_pred_out", ((d->p >> lane_) & 1u) ^ 1u);
    } else if (op && op->chw) {
      // A chwidth: the register's row as read, kept within its new width.
      // A widening must find the row already zero above the old element,
      // since every narrow write zero-extends (O-38): ccv-sim's widened
      // value is zero there, so a bit left behind fails here.
      // The new width is the instruction's (its immediate, as the record
      // has it), not OOE's dst_width, which names the old one (OI, AR-24).
      const size_t wi = op->chw == 2 ? 1 : 0;
      const unsigned nw = wi < rc->imms.size() ? unsigned(rc->imms[wi]) & 3u : kChw32;
      const uint32_t v = operand(m, 0, rc->seq) & elemMask(nw);
      if (const RegVal *d = gdef)
        if (v != (d->v[lane_] & elemMask(nw)))
          k_.failHeld(at, m.tid, "lane %u: seq %llu chwidth R%u to width code %u reads %08x, oracle %08x",
                      lane_, (unsigned long long)rc->seq, d->idx, nw, v, d->v[lane_] & elemMask(nw));
      put(r, c.lane_rcu, "result", v);
    } else if (const RegVal *d = gdef) {
      // A narrow destination is written zero-extended at its width code
      // (AR-24's interim on a full row), held to the record's width.
      // sec_dst_width is per section (RI-1): the op's own, its lowest
      // section's, section 0 for the full-width ops the S1 stubs model.
      const unsigned dw = getSec(m.payload, c.rcu_lane, "sec_dst_width", 0, ccv::kWChwidth);
      if (dw != rc->widthOf(d->idx))
        k_.failHeld(at, m.tid, "lane %u: seq %llu R%u written at width code %u, the record's %u", lane_,
                    (unsigned long long)rc->seq, d->idx, dw, rc->widthOf(d->idx));
      // lane-unmasked: ccv-sim's value as recorded, the slice's old bits
      // above the element and all, for the widening to find.
      const uint32_t dm = k_.brk == "lane-unmasked" ? ~0u : elemMask(dw);
      uint32_t v = d->v[lane_] & dm;
      // The lane wraps a narrow add or subtract itself, at its width (the
      // operands as they came, an immediate in its slot): the result is the
      // lane's, held to ccv-sim's. narrow-carry: the sum not wrapped, its
      // carry left above the element, for the widening to find.
      if (dm != ~0u && op && arithSign(op)) {
        const uint32_t a0 = operand(m, 0, rc->seq), a1 = operand(m, 1, rc->seq);
        const uint32_t full = arithSign(op) > 0 ? a0 + a1 : a0 - a1;
        if ((full & dm) != v)
          k_.failHeld(at, m.tid, "lane %u: seq %llu %s at width code %u gives %08x, oracle %08x", lane_,
                      (unsigned long long)rc->seq, op->name, dw, full & dm, v);
        v = k_.brk == "narrow-carry" ? full : full & dm;
        k_.hit("narrow_arith");
      }
      if (op && op->srd_sel >= 0) {
        const uint32_t o0 = operand(m, 0, rc->seq);
        v = op->or_lane ? (o0 | lane_) : o0;
        if (v != d->v[lane_])
          k_.fail("lane %u: seq %llu srd %u, oracle %u", lane_, (unsigned long long)rc->seq, v,
                  d->v[lane_]);
      }
      put(r, c.lane_rcu, "result", v);
    }
    if (on)
      if (const RegVal *d = rc->predDef())
        put(r, c.lane_rcu, "sec_pred_out", (d->p >> lane_) & 1u);
    // A predicate read as DATA (sel's selector), negate applied.
    if (on && op && op->pdata)
      if (const RegVal *p = rc->predUse()) {
        const bool neg = !rc->quals.empty() && ((rc->quals[0] >> 2) & 1);
        const bool want = (((p->p >> lane_) & 1u) != 0) != neg;
        if ((pdv != 0) != want)
          k_.failHeld(at, m.tid, "lane %u: seq %llu pred_data (sel's selector) wrong", lane_,
                      (unsigned long long)rc->seq);
      }
  }

  void atomLane(const Receiver::Msg &m, Bits &r, const OpInfo *op, const Record &rc, bool on,
                const std::string &at) {
    const Ch &c = ch();
    const uint32_t t = operand(m, 0, rc.seq), x = operand(m, 1, rc.seq);
    bool ok = true;
    const std::vector<unsigned> g = srcRegs(op, rc, 0, ok);
    if (isCas(op)) {
      casLane(m, r, op, rc, on, at, t, x, operand(m, 2, rc.seq), ok ? g : std::vector<unsigned>{});
      return;
    }
    if (on && ok)
      for (const RegVal *u : rc.gprUses())
        if (u->idx == g[2] && u->v[lane_] != x)
          k_.failHeld(at, m.tid, "lane %u: seq %llu atomic's rs (R%u) %08x, oracle %08x", lane_,
                      (unsigned long long)rc.seq, u->idx, x, u->v[lane_]);
    std::string nm = op->name + 5;                  // past "ATOM_"
    nm = nm.substr(0, nm.size() - 2);               // less "_G" / "_S"
    // atom-lane-old: N is T, the old word, so the write changes nothing.
    uint32_t v = 0;
    if (nm == "ADD") v = t + x;
    else if (nm == "MIN_S") v = int32_t(t) < int32_t(x) ? t : x;
    else if (nm == "MIN_U") v = t < x ? t : x;
    else if (nm == "MAX_S") v = int32_t(t) > int32_t(x) ? t : x;
    else if (nm == "MAX_U") v = t > x ? t : x;
    else if (nm == "AND") v = t & x;
    else if (nm == "OR") v = t | x;
    else if (nm == "XOR") v = t ^ x;
    else if (nm == "EXCH") v = x;
    else if (nm == "ADD_F") {
      // O-76: rounded as a 32-bit fadd rounds (the host's binary32 add,
      // round to nearest even), in the existing lane FP hardware.
      float a, b;
      std::memcpy(&a, &t, 4);
      std::memcpy(&b, &x, 4);
      const float sum = a + b;
      std::memcpy(&v, &sum, 4);
    } else k_.fail("lane %u: atomic %s has no semantics here", lane_, op->name);
    if (k_.brk == "atom-lane-old") v = t;
    k_.hit("atomic_lane");
    put(r, c.lane_rcu, "result", v);
  }

  /// A CAS's lane op, A2 (O-72; OI-127): T, the old word A1 read, against
  /// rs_cmp; N is rs_swap where they are equal, else T, which A3 writes
  /// back unchanged; and pd, the success, rides out on sec_pred_out for
  /// RCU to merge (A-43). Each pass re-executes it, so its checks are held
  /// and only the last, with every lane's own T, is judged.
  /// cas-swap-always: N is rs_swap whatever the compare says.
  /// cas-pd-inverted: pd drives the compare's opposite.
  void casLane(const Receiver::Msg &m, Bits &r, const OpInfo *op, const Record &rc, bool on,
               const std::string &at, uint32_t t, uint32_t cmp, uint32_t swap,
               const std::vector<unsigned> &g) {
    const Ch &c = ch();
    if (on && g.size() == 4)
      for (const RegVal *u : rc.gprUses())
        for (unsigned i = 0; i != 2; ++i)
          if (u->idx == g[2 + i] && u->v[lane_] != (i ? swap : cmp))
            k_.failHeld(at, m.tid, "lane %u: seq %llu CAS's %s (R%u) %08x, oracle %08x", lane_,
                        (unsigned long long)rc.seq, i ? "rs_swap" : "rs_cmp", u->idx,
                        i ? swap : cmp, u->v[lane_]);
    const bool ok = t == cmp;
    if (on)
      if (const RegVal *d = rc.predDef())
        if (ok != (((d->p >> lane_) & 1u) != 0))
          k_.failHeld(at, m.tid, "lane %u: seq %llu CAS %s (old %08x, rs_cmp %08x), oracle P%u %u",
                      lane_, (unsigned long long)rc.seq, ok ? "succeeds" : "fails", t, cmp, d->idx,
                      unsigned((d->p >> lane_) & 1u));
    k_.hit(on ? "cas_lane" : "cas_lane_off");
    put(r, c.lane_rcu, "result", ok || k_.brk == "cas-swap-always" ? swap : t);
    put(r, c.lane_rcu, "sec_pred_out", (ok != (k_.brk == "cas-pd-inverted")) ? 1u : 0u);
  }

  /// The copy-only op (A-38): no compute. An inactive lane returns
  /// merge_data, the masked load's old destination, which is what ccv-sim
  /// says the lane keeps; an enabled lane's result is don't-care, driven as
  /// poison, since RCU writes only the inactive lanes.
  void copy(const Receiver::Msg &m, Bits &r, bool on) {
    const Ch &c = ch();
    const Record *rc = rec(m.tid, "lane");
    if (!rc) return;
    const OpInfo *op = opByName(rc->op);
    // A load's, or a guarded or masked atomic's, for rd's inactive lanes
    // (A-38; a CAS is guarded, OI-127).
    if (!op || (op->cls != kLoad && op->cls != kAtomic)) {
      k_.fail("lane %u: a copy-only op for seq %llu, which is not a load", lane_,
              (unsigned long long)rc->seq);
      return;
    }
    bool want = (rc->mask >> lane_) & 1u;
    if (op->guard)
      if (const RegVal *p = rc->predUse()) {
        const bool neg = !rc->quals.empty() && ((rc->quals[0] >> 2) & 1);
        want = want && ((((p->p >> lane_) & 1u) != 0) != neg);
      }
    if (on != want)
      k_.fail("lane %u: seq %llu's copy has pred_bit %u, not the load's enable", lane_,
              (unsigned long long)rc->seq, unsigned(on));
    const uint32_t md = operand(m, kBypMerge, rc->seq);
    if (!on)
      if (const RegVal *d = rc->gprDef())
        if (md != d->v[lane_])
          k_.fail("lane %u: seq %llu's copy carries %08x, but R%u keeps %08x", lane_,
                  (unsigned long long)rc->seq, md, d->idx, d->v[lane_]);
    put(r, c.lane_rcu, "result", on ? 0xbad0c0deu ^ lane_ : md);
  }
};

// ---- RCU: the register file ----------------------------------------------------------

class Rcu : public Stub {
public:
  Rcu(int inst, Kernel &k) : Stub(inst, k) {
    // A register file comes up holding garbage: each physical GPR a distinct
    // pattern, so a read of one nothing wrote -- a missed merge or copy, a
    // rename that skipped the zero register -- cannot pass by reading zero.
    // The zero registers read zero (A-64).
    k.gpr.assign(256, {});
    for (unsigned p = 0; p != ccv::prov::kPhysRegs; ++p)
      for (unsigned l = 0; l != kLanes; ++l) k.gpr[p][l] = 0xdead0000u | p << 5 | l;
    k.pred.assign(256, 0);
    // A restore's rows wait until the warp's map is here (TI-13).
    holdsBack(ch().pca_rcu);
  }
  const char *kind() const override { return "rcu"; }

private:
  static constexpr unsigned kRes = ccv::kIssueResources;

  struct Alu {
    unsigned tag; const OpInfo *op; unsigned pdst, ppred; bool pwe;
    uint32_t active; uint64_t tid;
    bool merge; unsigned ppold;   ///< predicate merge source (A-43)
    bool copy = false;            ///< the copy-only op (A-38): op is null
    uint64_t accepted = 0;        ///< the cycle RCU took the issue
    uint64_t serial = 0;          ///< its key in wr_
    unsigned foot = kAllSecs;     ///< the sections it holds
  };
  /// One op's 32 lane messages, held until every lane has a credit, and
  /// which of its operands were read from a register a lane op in flight
  /// has yet to write (wr_): the lanes forward those (A-59).
  struct LaneOp {
    std::vector<Bits> lanes; Alu alu; uint64_t not_before = 0;
    std::array<int, kBypOperands> from_reg;       ///< -1: read from the PRF
    std::array<uint64_t, kBypOperands> from{};    ///< the producer's serial
    LaneOp(std::vector<Bits> l, const Alu &a, uint64_t nb = 0)
        : lanes(std::move(l)), alu(a), not_before(nb) { from_reg.fill(-1); }
  };
  /// A lane op in flight that writes a GPR, from RCU taking its issue until
  /// its results land, by destination. A dependant OOE woke at
  /// CCV_LAT_LANE_BYP reads a register named here, before the write: RCU
  /// names the producer's lead section and age in operand_byp and the lane
  /// forwards its own result (A-59, TI-8). RCU needs the destinations only.
  struct Writer { uint64_t serial; unsigned lead; const OpInfo *op; uint64_t sent = ~0ull; };

  std::deque<LaneOp> lane_q_;   ///< accepted, not yet sent to the lanes
  std::deque<Alu> alu_;         ///< sent to the lanes, in the order they answer
  std::deque<Q> to_ooe_, to_miu_;
  std::map<unsigned, Writer> wr_;
  uint64_t serial_ = 0;

  Bits done(unsigned tag) {
    Bits d = msgOf(ch().rcu_ooe);
    put(d, ch().rcu_ooe, "rob_tag", tag);
    // The row its issue named (OI-85), so OOE sets that row's done bit.
    // done-row: the next row instead, a done for a row the entry may not owe.
    put(d, ch().rcu_ooe, "done_row", (done_row_[tag] + (k_.brk == "done-row" ? 1u : 0u)) & 3u);
    return d;
  }
  std::map<unsigned, unsigned> done_row_;   ///< each rob_tag's row, from its issue
  /// The first slot of slot s's resource group: S0, P0 or R.
  static unsigned groupOf(unsigned s) {
    return s < kSlotP0 ? kSlotS0 : s < kSlotR ? kSlotP0 : kSlotR;
  }
  /// Slot s by its resource's name, and a footprint as S3..S0 (or P3..P0).
  static std::string res(unsigned s) {
    return s == kSlotR ? "R" : (s < kSlotP0 ? "S" : "P") + std::to_string(s - groupOf(s));
  }
  static std::string bits(unsigned f) {
    std::string b;
    for (unsigned k = kSecs; k-- != 0;) b += (f >> k) & 1u ? '1' : '0';
    return b;
  }

  /// Migration (TI-24; A-45): ccv_ooe_rcu_map and ccv_rau_rcu_mig, paired
  /// by warp and direction in either order.
  ///
  /// Out: the warp's rows to PCA one a cycle, one per architectural
  /// register, Ra as mig_row a, with no merging (TI-25 (1)); the zero
  /// register reads zero. The predicate row goes last,
  /// mig_row CCV_GPRS, its four predicates 32 bits each from bit 0, so PCA
  /// knows the transfer is whole when it lands (TI-24 (4)).
  ///
  /// In: PCA's rows, taken only once the warp's restore map and command are
  /// both here (until then they wait in their slot, credits held), each
  /// written as it is taken (TI-13): row a into the register the restore map
  /// names for Ra, the predicate row into its four predicates.
  struct MigReq { bool map = false, cmd = false, armed = false; std::vector<unsigned> gpr, pred; };
  std::map<std::pair<unsigned, unsigned>, MigReq> mig_;   ///< (warp, direction)
  std::deque<std::pair<unsigned, Bits>> rows_out_;        ///< warp, row message
  std::set<unsigned> unwritten_, unwritten_p_;            ///< a restore's rows and predicates, until written

  void migrate() {
    const Ch &c = ch();
    if (has(c.ooe_map, 0)) {
      const Bits m = take(c.ooe_map, 0).payload;
      const unsigned w = unsigned(get(m, c.ooe_map, "warp_id"));
      const unsigned dir = unsigned(get(m, c.ooe_map, "direction"));
      MigReq &q = mig_[{w, dir}];
      const FieldDesc &gm = field(c.ooe_map, "gpr_map"), &pm = field(c.ooe_map, "pred_map");
      const unsigned gw = gm.width / kArchGprs, pw = pm.width / kArchPreds;
      q.gpr.clear();
      q.pred.clear();
      for (unsigned a = 0; a != kArchGprs; ++a) q.gpr.push_back(unsigned(m.get(gm.lsb + a * gw, gw)));
      for (unsigned p = 0; p != kArchPreds; ++p) q.pred.push_back(unsigned(m.get(pm.lsb + p * pw, pw)));
      q.map = true;
      if (dir == 1)
        for (unsigned a = 0; a != kArchGprs; ++a) {
          if (q.gpr[a] == ccv::prov::kPhysZero)
            k_.fail("rcu: warp %u's restore map names the zero register (A-64)", w);
          // Restore gives each register a row of its own (TI-25 (1)).
          for (unsigned b = 0; b != a; ++b)
            if (q.gpr[b] == q.gpr[a])
              k_.fail("rcu: warp %u's restore map gives R%u and R%u one row", w, b, a);
        }
    }
    if (has(c.rau_rcu_mig, 0)) {
      const Bits m = take(c.rau_rcu_mig, 0).payload;
      const unsigned w = unsigned(get(m, c.rau_rcu_mig, "warp_id"));
      mig_[{w, unsigned(get(m, c.rau_rcu_mig, "direction"))}].cmd = true;
    }
    // A restore paired: every row and predicate its map names is unwritten
    // until its row lands.
    for (auto &[key, q] : mig_)
      if (key.second == 1 && q.map && q.cmd && !q.armed) {
        for (unsigned g : q.gpr) unwritten_.insert(g);
        for (unsigned p : q.pred) unwritten_p_.insert(p);
        q.armed = true;
      }
    for (auto it = mig_.begin(); it != mig_.end();) {
      const auto [w, dir] = it->first;
      const MigReq &q = it->second;
      if (dir != 0 || !q.map || !q.cmd) { ++it; continue; }
      // One row per architectural register, Ra as row a, with no merging of
      // shared or zero rows (AR's rev 114, TI-25 (1)): a register naming
      // the zero register moves a row of zeros.
      for (unsigned a = 0; a != kArchGprs; ++a) {
        const unsigned r = q.gpr[a];
        Bits row = msgOf(c.rcu_pca);
        put(row, c.rcu_pca, "warp_id", w);
        // mig-row-order: rows numbered from the end.
        put(row, c.rcu_pca, "mig_row", k_.brk == "mig-row-order" ? kArchGprs - 1 - a : a);
        const unsigned dl = field(c.rcu_pca, "row_data").lsb;
        for (unsigned l = 0; l != kLanes; ++l)
          row.set(dl + 32 * l, 32, r == ccv::prov::kPhysZero ? 0u : k_.gpr[r][l]);
        rows_out_.push_back({w, row});
      }
      Bits pr = msgOf(c.rcu_pca);
      put(pr, c.rcu_pca, "warp_id", w);
      put(pr, c.rcu_pca, "mig_row", kArchGprs);
      const unsigned dl = field(c.rcu_pca, "row_data").lsb;
      for (unsigned p = 0; p != kArchPreds; ++p)
        pr.set(dl + 32 * p, 32, q.pred[p] == ccv::prov::kPredZero ? 0u : k_.pred[q.pred[p]]);
      rows_out_.push_back({w, pr});
      it = mig_.erase(it);
    }
    if (!rows_out_.empty() && can(c.rcu_pca, 0)) {
      send(c.rcu_pca, 0, rows_out_.front().second, makeUid(IdClass::kNone, 0));
      rows_out_.pop_front();
    }
    // In: a row is taken only when its warp's restore map and command are
    // both here; it waits in its slot until then.
    if (has(c.pca_rcu, 0)) {
      const Bits &head = peek(c.pca_rcu, 0).payload;
      const unsigned w = unsigned(get(head, c.pca_rcu, "warp_id"));
      auto q = mig_.find({w, 1u});
      if (q != mig_.end() && q->second.map && q->second.cmd) {
        const Bits m = take(c.pca_rcu, 0).payload;
        const unsigned r = unsigned(get(m, c.pca_rcu, "mig_row"));
        const unsigned dl = field(c.pca_rcu, "row_data").lsb;
        const MigReq &mq = q->second;
        if (r >= kArchGprs) {
          for (unsigned p = 0; p != kArchPreds; ++p) {
            k_.pred[mq.pred[p]] = uint32_t(m.get(dl + 32 * p, 32));
            unwritten_p_.erase(mq.pred[p]);
          }
          // The predicate row closes the transfer: the warp's maps, for the
          // final compare, are the restore map's (an observation).
          for (unsigned a = 0; a != kArchGprs; ++a) k_.ratOf(w)[a] = mq.gpr[a];
          if (!k_.prat.empty() && w < k_.prat.size() && !k_.prat[w].empty())
            for (unsigned p = 0; p != kArchPreds; ++p) k_.prat[w][p] = mq.pred[p];
          mig_.erase(q);
        } else {
          // Row a is Ra's, written into the register the restore map names.
          for (unsigned l = 0; l != kLanes; ++l) k_.gpr[mq.gpr[r]][l] = uint32_t(m.get(dl + 32 * l, 32));
          unwritten_.erase(mq.gpr[r]);
        }
      }
    }
  }

  void work() override {
    migrate();
    const Ch &c = ch();
    // Register read sees this cycle's writes (OI-5): lane results and load
    // data land before the issues they may feed are read. CCV_LAT_L1_WAKE
    // brings an L1 hit's dependant to RCU in the very cycle its data does,
    // so without this a dependant OOE woke by the contract reads the old
    // value. no-rcu-bypass reads first, as the S1 RCU did.
    if (k_.brk == "no-rcu-bypass") issues();

    // Lane results, one message a cycle: all 32 lanes, or it is not lockstep.
    // A message holds a lane op's results (sec_valid), an SFU op's
    // (sfu_valid, at CCV_LAT_SFU; OI-145 (3)), or both: each lands on the
    // oldest op of its kind in flight, since an SFU op answers after lane
    // ops RCU took later.
    unsigned n = 0;
    for (unsigned l = 0; l != kLanes; ++l) n += has(c.lane_rcu, 0, l);
    if (n != 0 && n != kLanes) k_.fail("rcu: %u of 32 lanes answered", n);
    else if (n != 0) {
      std::vector<Receiver::Msg> ms;
      for (unsigned l = 0; l != kLanes; ++l) ms.push_back(take(c.lane_rcu, 0, l));
      bool lane_part = false, sfu_part = false;
      for (const Receiver::Msg &m : ms) {
        lane_part = lane_part || get(m.payload, c.lane_rcu, "sec_valid") != 0;
        sfu_part = sfu_part || get(m.payload, c.lane_rcu, "sfu_valid") != 0;
      }
      auto oldest = [&](bool sfu) {
        for (auto it = alu_.begin(); it != alu_.end(); ++it)
          if (isSfu(*it) == sfu) return it;
        return alu_.end();
      };
      if (!lane_part && !sfu_part) k_.fail("rcu: a lane message with no result in it");
      for (int sfu = 0; sfu != 2; ++sfu) {
        if (!(sfu ? sfu_part : lane_part)) continue;
        auto it = oldest(sfu);
        if (it == alu_.end()) {
          if (!sfu) k_.fail("rcu: lane results for nothing");
          else
            for (unsigned l = 0; l != kLanes; ++l)
              if (get(ms[l].payload, c.lane_rcu, "sfu_valid"))
                k_.fail("rcu: lane %u sfu_valid with no SFU op in flight (RA-16 (b))", l);
          continue;
        }
        const Alu a = *it;
        alu_.erase(it);
        land(a, ms);
      }
    }

    for (unsigned s = 0; s != kChans[c.miu_rcu].rate; ++s)
      while (has(c.miu_rcu, s)) {
        Receiver::Msg m = take(c.miu_rcu, s);
        // Stateless write-back: every destination arrives with the data,
        // echoed by MIU from the memop. No done: a memop's completion is
        // MIU's, on ccv_miu_ooe_cmpl (OI-4).
        const unsigned pd = unsigned(get(m.payload, c.miu_rcu, "phys_dst"));
        const uint32_t active = uint32_t(get(m.payload, c.miu_rcu, "active_mask"));
        // A predicate load (ld.pred, TI-36) writes its predicate alone: its
        // phys_dst is the zero register, which no write reaches.
        const bool pred_only = pd == ccv::prov::kPhysZero && get(m.payload, c.miu_rcu, "pred_we");
        if (pd == ccv::prov::kPhysZero && !pred_only)
          k_.fail("rcu: a load writes the zero register");
        // The slice it writes: dst_pos and dst_width, a whole row in S1.
        const unsigned dw = unsigned(get(m.payload, c.miu_rcu, "dst_width"));
        const unsigned dp = unsigned(get(m.payload, c.miu_rcu, "dst_pos"));
        if (dp != 0)
          k_.fail("rcu: a %u-bit load at position %u; only full-row loads are modelled in "
                  "the S1 stubs", 32u >> dw, dp);
        // A narrow load writes its row zero-extended from its width (AR-24's
        // interim; OA's rev 225).
        const uint32_t wmask = dw == kChw32 ? ~0u : (1u << (32u >> dw)) - 1;
        for (unsigned l = 0; l != kLanes && !pred_only; ++l)
          if ((active >> l) & 1u)   // an inactive lane keeps its old value
            k_.gpr[pd][l] = getLane(m.payload, c.miu_rcu, "load_data", l) & wmask;
        if (get(m.payload, c.miu_rcu, "pred_we")) {
          const unsigned pp = unsigned(get(m.payload, c.miu_rcu, "phys_pred"));
          const uint32_t pr = uint32_t(get(m.payload, c.miu_rcu, "pred_result"));
          k_.pred[pp] = (k_.pred[pp] & ~active) | (pr & active);
        }
      }
    if (k_.brk != "no-rcu-bypass") issues();

    // One lane message a cycle, every lane or none (lockstep): the oldest
    // op whose hold has passed. Only late-copy holds one, and the ops behind
    // it go first, as their contract requires.
    bool all = true;
    for (unsigned l = 0; l != kLanes; ++l) all = all && can(c.rcu_lane, 0, l);
    for (auto it = lane_q_.begin(); all && it != lane_q_.end(); ++it) {
      if (it->not_before > now_) continue;
      forward(*it);
      for (unsigned l = 0; l != kLanes; ++l) send(c.rcu_lane, 0, it->lanes[l], it->alu.tid, l);
      for (auto &w : wr_)
        if (w.second.serial == it->alu.serial) w.second.sent = now_;
      alu_.push_back(it->alu);
      lane_q_.erase(it);
      break;
    }
    // ccv_rcu_ooe_done: the RCU-only class (an op RCU executes alone, at
    // CCV_LAT_RCU) completes on its one slot, CCV_DONE_SLOT_RCU, and every
    // other done takes the lowest free of the rest, oldest first (OA's
    // response OI-93). A lane op's done leaves the cycle its write lands, at
    // V-35's bound exactly, so it cannot wait for a particular slot; R issues
    // one op a cycle, so the RCU-only slot is never contended.
    // rcu-done-pool: the RCU-only class takes the lowest free of all of them.
    const unsigned rate = kChans[c.rcu_ooe].rate, rs = ccv::prov::kDoneSlotRcu;
    static_assert(ccv::prov::kDoneSlotRcu < ccv::prov::kDoneSlots, "the RCU-only done slot is a slot");
    for (auto it = to_ooe_.begin(); it != to_ooe_.end();) {
      const bool rcu_only = it->slot == kRcuOnlyDone;
      const bool fixed = rcu_only && k_.brk != "rcu-done-pool";
      unsigned s = fixed ? rs : 0;
      if (!fixed)
        while (s != rate && ((s == rs && !rcu_only) || !can(c.rcu_ooe, s))) ++s;
      if (s == rate || !can(c.rcu_ooe, s)) { ++it; continue; }
      send(c.rcu_ooe, s, it->msg, it->tid);
      it = to_ooe_.erase(it);
    }
    // ccv_rcu_miu_addr is fixed_latency with bound slots (RA-21, RA-30):
    // MIU never stalls it, so an address goes on its cycle, and a slot that
    // is not free is a fault, never a wait.
    for (auto it = to_miu_.begin(); it != to_miu_.end(); it = to_miu_.erase(it)) {
      if (!can(c.rcu_miu, it->slot)) {
        k_.fail("rcu: MIU pipe %u's address slot is not free (fixed_latency)", it->slot);
        continue;
      }
      send(c.rcu_miu, it->slot, it->msg, it->tid);
    }
  }

  static bool isSfu(const Alu &a) { return !a.copy && a.op && a.op->byp == int(kBypSfu); }
  /// A lane op's results: every section it held, from all 32 lanes; an SFU
  /// op's, its sfu_result (RA-16 (b): RCU writes it from its own SFU
  /// descriptor, at CCV_LAT_SFU).
  void land(const Alu &a, const std::vector<Receiver::Msg> &ms) {
    const Ch &c = ch();
    const bool sfu = isSfu(a);
    uint32_t po_mask = 0;
    for (unsigned l = 0; l != kLanes; ++l) {
      const Receiver::Msg &m = ms[l];
      // A shared message carries the lane op's tid; the SFU part is matched
      // by kind and age, not by it.
      if (!sfu && m.tid != a.tid) k_.fail("rcu: lane %u answered for another instruction", l);
      if (!sfu && get(m.payload, c.lane_rcu, "sec_valid") != a.foot)
        k_.fail("rcu: lane %u's results hold sections %x, not seq %llu's %x", l,
                unsigned(get(m.payload, c.lane_rcu, "sec_valid")),
                (unsigned long long)uidSeq(a.tid), a.foot);
      if (sfu && !get(m.payload, c.lane_rcu, "sfu_valid"))
        k_.fail("rcu: lane %u has no SFU result for seq %llu", l, (unsigned long long)uidSeq(a.tid));
      if (sfu && now_ - a.accepted != ccv::prov::kLatSfu - 1)
        k_.fail("rcu: seq %llu's SFU result reached the PRF %llu cycles after RCU took it, "
                "not CCV_LAT_SFU - 1 = %u", (unsigned long long)uidSeq(a.tid),
                (unsigned long long)(now_ - a.accepted), ccv::prov::kLatSfu - 1);
      const uint32_t v = uint32_t(get(m.payload, c.lane_rcu, sfu ? "sfu_result" : "result"));
      if (a.copy) {
        // The copy writes only the load's inactive lanes (A-38, A-44).
        if (!((a.active >> l) & 1u)) k_.gpr[a.pdst][l] = v;
        continue;
      }
      // Per-lane write enables (A-44), all on for an ordinary op: an
      // inactive lane's result is its merge_data, so a partial write
      // preserves what it does not write (ISA invariant 10) by merging.
      if (a.op->gdst) k_.gpr[a.pdst][l] = v;
      // A full-width op's predicate rides on its lead section, S0.
      po_mask |= uint32_t(get(m.payload, c.lane_rcu, "sec_pred_out") & 1u) << l;
    }
    if (a.copy) {
      // Within CCV_LAT_LANE of acceptance: the contract OOE clears the
      // load's copy-pending on.
      if (now_ - a.accepted > ccv::prov::kLatLane)
        k_.fail("rcu: seq %llu's copy reached the PRF %llu cycles after RCU took it; "
                "CCV_LAT_LANE is %u", (unsigned long long)uidSeq(a.tid),
                (unsigned long long)(now_ - a.accepted), ccv::prov::kLatLane);
      return;
    }
    if (a.op->gdst) {
      auto w = wr_.find(a.pdst);
      if (w != wr_.end() && w->second.serial == a.serial) wr_.erase(w);
    }
    // Predicates merge HERE, by read-modify-write of the 32-bit row from
    // the old destination (A-43): the lanes' bits on active lanes, the
    // old ones elsewhere. ignore-mask drops the mask, which writes the
    // switched-off lanes' poison.
    if (a.pwe) {
      const uint32_t on = k_.brk == "ignore-mask" ? 0xffffffffu : a.active;
      k_.pred[a.ppred] = ((a.merge ? k_.pred[a.ppold] : 0u) & ~on) | (po_mask & on);
    }
    // Its class names its slot, wherever it ran (movi-in-lane's movi stays
    // RCU-only; OA's response OI-93).
    // --break slot-field-aux sets aux on a pool done: aux is defined only on
    // CCV_DONE_SLOT_RCU (slot_fields), and the sender refuses it elsewhere.
    Bits dn = done(a.tag);
    if (k_.brk == "slot-field-aux" && !rcuOnlyDone(a.op))
      put(dn, c.rcu_ooe, "aux", 1u);
    to_ooe_.push_back({rcuOnlyDone(a.op) ? kRcuOnlyDone : kPoolDone, dn, a.tid});
  }

  /// This cycle's issues, one slot per select resource: S0-S3, P0-P3, R.
  /// V-60 first. Each lead sits in its footprint's lowest slot, every other
  /// slot of the footprint carries its continuation, and no slot belongs to
  /// two footprints. Then each lead, in slot order.
  void issues() {
    const Ch &c = ch();
    std::array<Receiver::Msg, kRes> m{};
    std::array<bool, kRes> got{};
    for (unsigned s = 0; s != kRes; ++s)
      if ((got[s] = has(c.ooe_rcu, s))) m[s] = take(c.ooe_rcu, s);
    auto cont = [&](unsigned s) { return get(m[s].payload, c.ooe_rcu, "cont") != 0; };
    auto tag = [&](unsigned s) { return unsigned(get(m[s].payload, c.ooe_rcu, "rob_tag")); };
    auto seq = [&](unsigned s) { return (unsigned long long)uidSeq(m[s].tid); };
    std::array<int, kRes> owner;
    owner.fill(-1);
    for (unsigned s = 0; s != kRes; ++s) {
      // A lead copy (RA-43, RA 109 (c)) is its payload field a cycle early:
      // one that differs is refused by name, on a lead's slot or a
      // continuation's.
      if (got[s])
        if (const IssueLeadCopy *x = issueLeadCopyBroken(m[s].payload, c.ooe_rcu, s))
          k_.fail("rcu: seq %llu on %s: %s %#llx differs from its payload's %s %#llx (a lead copy, RA-43)",
                  seq(s), res(s).c_str(), x->lead,
                  (unsigned long long)get(m[s].payload, c.ooe_rcu, x->lead), x->field,
                  (unsigned long long)get(m[s].payload, c.ooe_rcu, x->field));
      if (got[s] && cont(s))
        for (const char *f : {"lead_sec_mask", "lead_src_used", "lead_imm_used", "lead_merge_used",
                              "lead_guard_used", "lead_guard_pred"})
          if (get(m[s].payload, c.ooe_rcu, f))
            k_.fail("rcu: seq %llu's continuation on %s sets %s; a continuation's enables and moved leads are zero",
                    seq(s), res(s).c_str(), f);
      if (!got[s] || cont(s)) continue;
      const unsigned fp = unsigned(get(m[s].payload, c.ooe_rcu, "footprint"));
      const unsigned base = groupOf(s);
      if (base == kSlotR) {
        if (fp)
          k_.fail("rcu: seq %llu holds R with footprint %s; R takes none", seq(s),
                  bits(fp).c_str());
        owner[s] = int(s);
        continue;
      }
      for (unsigned b = 0; b != kSecs; ++b) {
        if (!((fp >> b) & 1u)) continue;
        const unsigned t = base + b;
        if (owner[t] >= 0) {
          k_.fail("rcu: V-60: seq %llu's footprint %s overlaps seq %llu's at %s", seq(s),
                  bits(fp).c_str(), seq(unsigned(owner[t])), res(t).c_str());
          continue;
        }
        owner[t] = int(s);
      }
      if (!fp || base + unsigned(__builtin_ctz(fp)) != s)
        k_.fail("rcu: seq %llu sits in %s, which is not its footprint %s's lowest", seq(s),
                res(s).c_str(), bits(fp).c_str());
    }
    for (unsigned s = 0; s != kRes; ++s) {
      if (!got[s]) continue;
      const int o = owner[s];
      if (o < 0)
        k_.fail("rcu: %s carries seq %llu outside every footprint", res(s).c_str(), seq(s));
      else if (unsigned(o) != s && (!cont(s) || tag(s) != tag(unsigned(o))))
        k_.fail("rcu: %s, in seq %llu's footprint, carries no continuation of it",
                res(s).c_str(), seq(unsigned(o)));
    }
    for (unsigned s = 0; s != kRes; ++s)
      if (owner[s] >= 0 && unsigned(owner[s]) != s && !got[s])
        k_.fail("rcu: %s, in seq %llu's footprint, carries nothing", res(s).c_str(),
                seq(unsigned(owner[s])));
    for (unsigned s = 0; s != kRes; ++s)
      if (got[s] && !cont(s)) issue(s, m[s]);
  }

  /// A register a lane op reads or writes, by its position and width code,
  /// never past its row. A narrow register sits in a full row at position 0
  /// (AR-24's interim, DA tab rev 87; OA's rev 225): its width code is its
  /// semantics, not its placement. A packed one, at another position, waits
  /// for the full narrow-register build.
  void slice(const Receiver::Msg &m, const char *what, unsigned w, unsigned pos) {
    const unsigned long long seq = uidSeq(m.tid);
    if (maskOf(w, pos) & ~kAllSecs)
      k_.fail("rcu: seq %llu's %s, a %u-bit register at position %u, overruns its row", seq,
              what, 32u >> w, pos);
    else if (w != kChw32 && pos != 0)
      k_.fail("rcu: seq %llu's %s is a %u-bit register at position %u; only full-row "
              "registers are modelled in the S1 stubs", seq, what, 32u >> w, pos);
  }

  /// At the lane op's send: name each operand read before its producer's
  /// write in operand_byp, by the producer's lead section and its age, the
  /// cycles since the producer left for the lanes. The lanes see the same
  /// distance between the two arrivals, since both cross the same link.
  void forward(LaneOp &lo) {
    const Ch &c = ch();
    bool fwd = false;
    for (unsigned i = 0; i != kBypOperands; ++i) {
      if (lo.from_reg[i] < 0) continue;
      const unsigned preg = unsigned(lo.from_reg[i]);
      const unsigned long long seq = uidSeq(lo.alu.tid);
      auto w = wr_.find(preg);
      if (w == wr_.end() || w->second.serial != lo.from[i]) {
        // The write landed between RCU's read and this send, which only a
        // send held for credit can see: read it again.
        for (unsigned l = 0; l != kLanes; ++l)
          if (i == kBypMerge) put(lo.lanes[l], c.rcu_lane, "merge_data", k_.gpr[preg][l]);
          else lo.lanes[l].set(field(c.rcu_lane, "operand").lsb + 32 * i, 32, k_.gpr[preg][l]);
        continue;
      }
      if (w->second.sent == ~0ull) {
        k_.fail("rcu: seq %llu leaves for the lanes before the producer of its operand %u",
                seq, i);
        continue;
      }
      const uint64_t age = now_ - w->second.sent;
      const unsigned floor = laneFwdPoint(w->second.op);
      const unsigned origin = laneSlotOrigin(w->second.op);
      if (age < floor) {
        k_.fail("rcu: seq %llu reads operand %u %llu cycles after its lane producer; "
                "its forward point is %u", seq, i, (unsigned long long)age, floor);
        continue;
      }
      if (age - origin >= (1u << ccv::prov::kWLaneBypAge)) {
        k_.fail("rcu: seq %llu operand %u's producer is %llu cycles ahead, past the "
                "bypass window", seq, i, (unsigned long long)age);
        continue;
      }
      if (k_.brk == "no-lane-bypass") continue;
      // Every section of the port: the consumer is full width, and so is
      // its producer, whose lead section names it.
      const unsigned sel = 1u | w->second.lead << 1 |
                           unsigned(age - origin) << (1 + kBypSecBits);
      for (unsigned l = 0; l != kLanes; ++l)
        for (unsigned k = 0; k != kSecs; ++k)
          if ((lo.alu.foot >> k) & 1u)
            putSec(lo.lanes[l], c.rcu_lane, "operand_byp", k * kBypOperands + i,
                   ccv::prov::kWLaneBypSel, sel);
      fwd = true;
    }
    if (fwd) k_.hit("lane_byp");
  }

  /// Record which of a lane op's operands a lane op in flight has yet to
  /// write, and enter the op itself in wr_ if it writes a GPR.
  void inFlight(LaneOp &lo, unsigned lead, const std::array<int, kBypOperands> &reads,
                int writes) {
    lo.alu.serial = ++serial_;
    for (unsigned i = 0; i != kBypOperands; ++i) {
      if (reads[i] < 0) continue;
      auto w = wr_.find(unsigned(reads[i]));
      if (w == wr_.end()) continue;
      lo.from_reg[i] = reads[i];
      lo.from[i] = w->second.serial;
    }
    if (writes >= 0) wr_[unsigned(writes)] = {lo.alu.serial, lead, lo.alu.op};
  }

  /// The lane message's control for a full-width op: every section holds
  /// it, S0 owns them all, and the lead carries each port's and the
  /// destination's position and width. Operands, merge_data and the enables
  /// are per lane.
  Bits laneMsg(const Receiver::Msg &m, unsigned opc) {
    const Ch &c = ch();
    Bits o = msgOf(c.rcu_lane);
    for (unsigned k = 0; k != kSecs; ++k)
      putSec(o, c.rcu_lane, "sec_opcode", k, ccv::prelim::kWOpcode, opc);
    put(o, c.rcu_lane, "section_en", kAllSecs);
    put(o, c.rcu_lane, "sec_owner", 0);   // every section S0's: one op
    for (unsigned i = 0; i != kBypOperands; ++i) {
      const bool mg = i == kBypMerge;
      putSec(o, c.rcu_lane, "sec_opnd_width", i, ccv::kWChwidth,
             mg ? unsigned(get(m.payload, c.ooe_rcu, "dst_width"))
                : getSec(m.payload, c.ooe_rcu, "src_width", i, ccv::kWChwidth));
      putSec(o, c.rcu_lane, "sec_opnd_pos", i, ccv::kWPhysPos,
             mg ? unsigned(get(m.payload, c.ooe_rcu, "old_dst_pos"))
                : getSec(m.payload, c.ooe_rcu, "src_pos", i, ccv::kWPhysPos));
    }
    put(o, c.rcu_lane, "sec_dst_width", get(m.payload, c.ooe_rcu, "dst_width"));
    put(o, c.rcu_lane, "sec_dst_pos", get(m.payload, c.ooe_rcu, "dst_pos"));
    return o;
  }

  void issue(unsigned s, const Receiver::Msg &m) {
    const Ch &c = ch();
    // dirty-zero: the zero registers read as garbage. The merge kernel's
    // first guarded writes and its read of an unwritten register must show
    // it (A-64).
    if (k_.brk == "dirty-zero") {
      k_.gpr[ccv::prov::kPhysZero].fill(0x5a5a5a5au);
      k_.pred[ccv::prov::kPredZero] = 0xa5a5a5a5u;
    }
    const unsigned tag = unsigned(get(m.payload, c.ooe_rcu, "rob_tag"));
    const unsigned opc = unsigned(get(m.payload, c.ooe_rcu, "opcode"));
    const OpInfo *op = opc == kOpCopy ? nullptr : opByCode(opc);
    // The ROB entry's row (OI-85): the op's done echoes it.
    done_row_[tag] = unsigned(get(m.payload, c.ooe_rcu, "done_row"));
    if (!op && opc != kOpCopy) { k_.fail("rcu: unknown opcode"); return; }
    // An atomic's step (AR-21; IS-21): its row says which, and RCU reads
    // it as that step's shape, a load's, a lane op's or a store's. The
    // lanes get the atomic's opcode, opc, for A2.
    if (op && op->cls == kAtomic) {
      const unsigned row = done_row_[tag];
      const OpInfo *st = atomStep(row, op);
      if (!st) {
        k_.fail("rcu: seq %llu, %s, issued with row %u, no step of an atomic's",
                (unsigned long long)uidSeq(m.tid), op->name, row);
        return;
      }
      // A CAS's A2 writes its pd (OI-127, OA rev 380): DEC's second slot
      // carries it, and OOE issues A2 with its name and pred_we.
      if (st == &kCasA2 && !get(m.payload, c.ooe_rcu, "pred_we"))
        k_.fail("rcu: seq %llu, %s's A2, writes no predicate; a CAS writes pd",
                (unsigned long long)uidSeq(m.tid), op->name);
      k_.hit(row == 0 ? "atom_a1" : row == 2 ? "atom_a2" : "atom_a3");
      op = st;
    }
    // Each class on its own resources: lane ops (the copy among them) on
    // the sections, memops on the pipes, RCU-only ops on R.
    // An arrive carrying its release fence is a fence here (AR-505).
    const bool mem = op && (op->cls == kLoad || op->cls == kStore || op->cls == kFence || releaseFence(op));
    const unsigned want = mem ? kSlotP0 : op && execRcu(op) ? kSlotR : kSlotS0;
    if (groupOf(s) != want)
      k_.fail("rcu: seq %llu, %s, issued on %s; its class issues on %s",
              (unsigned long long)uidSeq(m.tid), op ? op->name : "a copy", res(s).c_str(),
              want == kSlotS0 ? "S0-S3" : want == kSlotP0 ? "P0-P3" : "R");
    const unsigned fp = unsigned(get(m.payload, c.ooe_rcu, "footprint"));
    // A predicate-only load's copy merges in RCU and reaches no lane, so it
    // has no width of its own to model (TI-36 (b)).
    const bool pred_copy = !op && get(m.payload, c.ooe_rcu, "pred_we") &&
                           get(m.payload, c.ooe_rcu, "phys_dst") == ccv::prov::kPhysZero;
    if (want != kSlotR && fp != kAllSecs && !pred_copy)
      k_.fail("rcu: seq %llu's footprint %s; only full-width ops are modelled in the S1 stubs",
              (unsigned long long)uidSeq(m.tid), bits(fp).c_str());
    // The lead (RA-31; OA's rev 307): a clear bit is a promise that the op
    // does not use that operand group, which RCU then never loads. One
    // refusal an issue, the first promise its payload breaks.
    {
      const unsigned lsec = unsigned(get(m.payload, c.ooe_rcu, "lead_sec_mask"));
      const unsigned lsrc = unsigned(get(m.payload, c.ooe_rcu, "lead_src_used"));
      const bool limm = get(m.payload, c.ooe_rcu, "lead_imm_used") != 0;
      const bool lmrg = get(m.payload, c.ooe_rcu, "lead_merge_used") != 0;
      const bool lgrd = get(m.payload, c.ooe_rcu, "lead_guard_used") != 0;
      unsigned rd = 0;
      for (unsigned i = 0; op && i != op->nsrc; ++i)
        if (!(op->alu_imm >= 0 && int(i) == op->imm_slot)) rd |= 1u << i;
      const bool imm = op && (op->alu_imm >= 0 || op->srd_sel >= 0 || op->cls == kPredLogic || isCall(op));
      // lead_sec_mask is exact (OA's rev 403 on RI-31): the footprint, bit
      // for bit, so a superset is refused too.
      if (lsec != fp)
        k_.fail("rcu: seq %llu, %s: lead_sec_mask %s differs from its footprint %s (exact, OA's rev 403)",
                (unsigned long long)uidSeq(m.tid), op ? op->name : "a copy", bits(lsec).c_str(),
                bits(fp).c_str());
      const char *why = lsec != fp ? nullptr
                        : (rd & ~lsrc) ? "a source its lead says is unused"
                        : imm && !limm ? "an immediate its lead says is unused"
                        : get(m.payload, c.ooe_rcu, "merge_en") && !lmrg ? "a merge its lead says is unused"
                        // A copy reads its guard too; the always-true one
                        // (the zero predicate negated) needs no lead.
                        : (!op || op->guard || op->pdata) && !lgrd &&
                          !(issueGuardPred(m.payload, c.ooe_rcu) == ccv::prov::kPredZero &&
                            get(m.payload, c.ooe_rcu, "pred_neg"))
                            ? "a predicate its lead says is unused" : nullptr;
      if (why)
        k_.fail("rcu: seq %llu, %s, reads %s (lead sections %s, sources %s)",
                (unsigned long long)uidSeq(m.tid), op ? op->name : "a copy", why,
                bits(lsec).c_str(), bits(lsrc).c_str());
    }
    // Every register named, at its width and position.
    const unsigned dw = unsigned(get(m.payload, c.ooe_rcu, "dst_width"));
    const bool merge = get(m.payload, c.ooe_rcu, "merge_en") != 0;
    if (!op || op->gdst)
      slice(m, "destination", dw, unsigned(get(m.payload, c.ooe_rcu, "dst_pos")));
    if (merge) slice(m, "old destination", dw, unsigned(get(m.payload, c.ooe_rcu, "old_dst_pos")));
    for (unsigned i = 0; op && i != op->nsrc; ++i)
      if (!(op->alu_imm >= 0 && int(i) == op->imm_slot))
        slice(m, i == 0 ? "first source" : i == 1 ? "second source" : "third source",
              getSec(m.payload, c.ooe_rcu, "src_width", i, ccv::kWChwidth),
              getSec(m.payload, c.ooe_rcu, "src_pos", i, ccv::kWPhysPos));
    if (!op) { issueCopy(s, m); return; }
    const unsigned pd = unsigned(get(m.payload, c.ooe_rcu, "phys_dst"));
    // Moved to the lead (RA 109 (a), (b)): the guard's predicate on every
    // slot, and R's source rows.
    const unsigned pp = issueGuardPred(m.payload, c.ooe_rcu);
    const unsigned ppd = unsigned(get(m.payload, c.ooe_rcu, "phys_pred_dst"));
    const bool pwe = get(m.payload, c.ooe_rcu, "pred_we") != 0;
    // Merge (A-33, A-43): the old destinations, read like any source. Only
    // with merge_en set may a lane be inactive, so only then are they read.
    const unsigned pold = unsigned(get(m.payload, c.ooe_rcu, "phys_old_dst"));
    const unsigned ppold = unsigned(get(m.payload, c.ooe_rcu, "phys_pred_old_dst"));
    unsigned src[3];
    issueSrcRows(m.payload, c.ooe_rcu, s, src);
    // A restored warp's registers are read only once their rows are
    // written (TI-13, OA's check on Q-39): done means written.
    for (unsigned i = 0; i != op->nsrc; ++i)
      if (!(op->alu_imm >= 0 && int(i) == op->imm_slot) && unwritten_.count(src[i]))
        k_.fail("rcu: seq %llu reads row %u before its restore row is written",
                (unsigned long long)uidSeq(m.tid), src[i]);
    if ((op->guard || op->pdata) && unwritten_p_.count(pp))
      k_.fail("rcu: seq %llu reads predicate %u before its restore row is written",
              (unsigned long long)uidSeq(m.tid), pp);
    // The zero registers are read, never written (A-64).
    if ((op->gdst && pd == ccv::prov::kPhysZero) || (pwe && ppd == ccv::prov::kPredZero))
      k_.fail("rcu: seq %llu writes a zero register", (unsigned long long)uidSeq(m.tid));
    // Active lanes = issue mask AND guard. RCU is the one block holding both
    // -- the issue mask arrives here, the predicate values live here -- so
    // it is the sole producer of active_mask, and sec_pred_bit is the same
    // computation per lane. A predicate read as DATA (por's sources) is not
    // a guard and does not narrow it (Q-27).
    const uint32_t issue = uint32_t(get(m.payload, c.ooe_rcu, "issue_mask"));
    const uint32_t guard = get(m.payload, c.ooe_rcu, "pred_neg") ? ~k_.pred[pp] : k_.pred[pp];
    // pdata-guard: a predicate read as data (st.pred's, sel's) taken as a
    // guard too, narrowing the lanes it acts on (OA's response TI-36 (c)).
    const bool gated = op->guard || (k_.brk == "pdata-guard" && op->pdata);
    const uint32_t active = issue & (gated ? guard : 0xffffffffu);
    const uint32_t imm0 = issueImm(m.payload, c.ooe_rcu, s);

    // An op RCU executes must have no per-lane input: RCU has the register
    // file, but per-lane work is the lanes' (Q-32). A wait's rs is one
    // lane's, picked out, not per-lane work (oneLaneSrc).
    if (inRcu(op->cls) && !oneLaneSrc(op))
      if (const Record *r = rec(m.tid, "rcu"))
        if (perLaneInput(op, *r))
          k_.fail("rcu: %s has a per-lane input; the lane executes it (Q-32)", op->name);
    // R's one GPR write port (RA-16 (a)): shared by every R-pipe class only
    // while each writes at A+2. --break r-write-coll-late moves the
    // collectives' write to A + CCV_LAT_COLLECTIVE - 1, which needs a port of
    // its own, so each GPR-writing collective is refused here.
    if (execRcu(op) && op->gdst) {
      const unsigned at = rWriteAt(op, k_.brk == "r-write-coll-late");
      if (at != kRWriteAt)
        k_.fail("rcu: seq %llu, %s, writes its GPR at A+%u; R's write port is shared only "
                "while every R-pipe class writes at A+%u (RA-16 (a))",
                (unsigned long long)uidSeq(m.tid), op->name, at, kRWriteAt);
    }
    // An immediate move is warp-level: RCU writes the immediate straight into
    // the register file on the issue-mask lanes, with no lane round trip.
    // (--break movi-in-lane sends it to the lanes instead, which must refuse.)
    // pmov.imm (section 3; RA-19, IS rev 183, ccv-sim at b83777e): the
    // immediate's bit n is lane n's predicate bit on the issue-mask lanes;
    // the others keep the old predicate's, which RCU holds, so it merges
    // here with no lane trip. pmov-all-lanes writes all 32 instead.
    if (op->cls == kImm && op->pwrite) {
      if (!pwe) k_.fail("rcu: %s without pred_we", op->name);
      const uint32_t im = k_.brk == "pmov-all-lanes" ? ~0u : uint32_t(get(m.payload, c.ooe_rcu, "issue_mask"));
      const unsigned pold = unsigned(get(m.payload, c.ooe_rcu, "phys_pred_old_dst"));
      k_.pred[ppd] = (uint32_t(imm0) & im) | (k_.pred[pold] & ~im);
      if (const Record *r = rec(m.tid, "rcu"))
        if (const RegVal *d = r->predDef())
          if (k_.pred[ppd] != d->p)
            k_.fail("rcu: seq %llu P%u = %08x, oracle %08x", (unsigned long long)r->seq, d->idx,
                    k_.pred[ppd], d->p);
      to_ooe_.push_back({kRcuOnlyDone, done(tag), m.tid});
      return;
    }
    // The warp collectives (Format G; O-85, RA-20, DA tab rev 100). RCU
    // executes them beside the register file, which every lane's operand is
    // in (Q-32). Participating lanes are issue mask AND guard (active), and
    // only they are written; the others keep the old destination. A shuffle
    // reads its source lane whether or not that lane participates. OOE wakes
    // one early behind an L1 load and replays it on a miss, so it is judged,
    // as a lane's op is, only on its last execution.
    if (op->cross) {
      k_.executing("rcu", m.tid);
      const std::string nm = op->name;
      // A narrow destination zero-extends at its width code (AR-24).
      const uint32_t em = elemMask(unsigned(get(m.payload, c.ooe_rcu, "dst_width")));
      const Record *r = rec(m.tid, "rcu");
      // A predicate source rides in imm as predicate logic's first (TI-1).
      auto psrc = [&]() {
        constexpr unsigned w = ccv::prov::kWPhysPred;
        const unsigned q = imm0 & ((1u << (w + 1)) - 1);
        const unsigned p = q & ((1u << w) - 1);
        if (p >= k_.pred.size()) {
          k_.fail("rcu: seq %llu names predicate %u", (unsigned long long)uidSeq(m.tid), p);
          return 0u;
        }
        return (q >> w) & 1 ? ~k_.pred[p] : k_.pred[p];
      };
      if (op->gdst) {
        uint32_t v[kLanes];
        if (nm == "BALLOT") {
          const uint32_t b = psrc() & active;
          for (unsigned l = 0; l != kLanes; ++l) v[l] = b & em;
        } else {
          const bool reg = nm.size() > 2 && nm.compare(nm.size() - 2, 2, "_R") == 0;
          const std::string mode = nm.substr(5, nm.find('_', 5) == std::string::npos
                                                    ? std::string::npos : nm.find('_', 5) - 5);
          for (unsigned l = 0; l != kLanes; ++l) {
            // shfl-wrap: a source outside 0..31 wraps modulo 32 instead of
            // keeping the lane's own (CP's -ccv-test-shfl-wrap).
            const unsigned cc = (reg ? k_.gpr[src[1]][l] : imm0) & 31u;
            int j = mode == "IDX" ? int(cc) : mode == "UP" ? int(l) - int(cc)
                  : mode == "DOWN" ? int(l + cc) : int(l ^ cc);
            if (j < 0 || j >= int(kLanes)) j = k_.brk == "shfl-wrap" ? (j & 31) : int(l);
            v[l] = k_.gpr[src[0]][j] & em;
          }
        }
        // coll-issue-only: participation is the issue mask alone, the guard
        // ignored (CP's -ccv-test-collective-issue).
        const uint32_t part = k_.brk == "coll-issue-only" ? issue : active;
        for (unsigned l = 0; l != kLanes; ++l)
          k_.gpr[pd][l] = (part >> l) & 1u ? v[l] : k_.gpr[pold][l];
        if (r)
          if (const RegVal *d = r->gprDef())
            for (unsigned l = 0; l != kLanes; ++l)
              if (((active >> l) & 1u) && k_.gpr[pd][l] != (d->v[l] & em)) {
                // Issued in a group other than ccv-sim's: grouping-dependent
                // (TI-881 (d)), not a failure.
                if (!k_.groupHeld("rcu", m.tid, "collective result"))
                  k_.failHeld("rcu", m.tid, "rcu: seq %llu R%u lane %u = %08x, oracle %08x",
                              (unsigned long long)r->seq, d->idx, l, k_.gpr[pd][l], d->v[l]);
                break;
              }
      } else {
        // vote.any, vote.all (over the participating lanes: any = 0 and
        // all = 1 with none) and unballot, the diagonal: lane l's bit l of
        // its own rs, 0 past rs's width.
        uint32_t v = 0;
        const uint32_t part = k_.brk == "coll-issue-only" ? issue : active;
        if (nm == "VOTE_ANY") v = (psrc() & part) ? ~0u : 0u;
        else if (nm == "VOTE_ALL") v = ((psrc() & part) == part) ? ~0u : 0u;
        else if (nm == "UNBALLOT") {
          const unsigned sw = unsigned(get(m.payload, c.ooe_rcu, "src_width")) & 3u;
          const unsigned bits = 32u >> sw;
          for (unsigned l = 0; l != kLanes; ++l) {
            // unballot-lowest: RA's lowest-participating-lane reading, which
            // O-85 replaced (CP's -ccv-test-unballot-lowest).
            const unsigned from = k_.brk == "unballot-lowest" && part ? unsigned(__builtin_ctz(part)) : l;
            if (l < bits) v |= ((k_.gpr[src[0]][from] >> l) & 1u) << l;
          }
        } else k_.fail("rcu: collective %s has no semantics here", op->name);
        if (!pwe) k_.fail("rcu: %s without pred_we", op->name);
        k_.pred[ppd] = ((merge ? k_.pred[ppold] : 0u) & ~part) | (v & part);
        if (r)
          if (const RegVal *d = r->predDef())
            if (k_.pred[ppd] != d->p && !k_.groupHeld("rcu", m.tid, "collective result"))
              k_.failHeld("rcu", m.tid, "rcu: seq %llu P%u = %08x, oracle %08x",
                          (unsigned long long)r->seq, d->idx, k_.pred[ppd], d->p);
      }
      to_ooe_.push_back({kPoolDone, done(tag), m.tid});
      return;
    }
    if (op->cls == kImm && k_.brk != "movi-in-lane") {
      // RCU executes it, so RCU merges it: inactive lanes keep the old
      // destination's values (merge_en is set whenever one can exist).
      // A narrow destination zero-extends at its width code (AR-24).
      const uint32_t em = elemMask(unsigned(get(m.payload, c.ooe_rcu, "dst_width")));
      for (unsigned l = 0; l != kLanes; ++l)
        k_.gpr[pd][l] = (active >> l) & 1u ? imm0 & em : k_.gpr[pold][l];
      if (const Record *r = rec(m.tid, "rcu"))
        if (const RegVal *d = r->gprDef())
          for (unsigned l = 0; l != kLanes; ++l)
            if (((active >> l) & 1u) && k_.gpr[pd][l] != (d->v[l] & em)) {
              k_.fail("rcu: seq %llu R%u lane %u = %08x, oracle %08x",
                      (unsigned long long)r->seq, d->idx, l, k_.gpr[pd][l], d->v[l]);
              break;
            }
      to_ooe_.push_back({kRcuOnlyDone, done(tag), m.tid});
      return;
    }
    // Predicate logic executes HERE, beside the predicate file, and never
    // reaches a lane (O-33's second obligation; round 16). Its two sources
    // arrive renamed, in imm (TI-1): each CCV_P_W_PHYS_PRED bits of physical
    // predicate and a negate above it, read as the guard is (lead_guard_pred).
    if (op->cls == kPredLogic) {
      constexpr unsigned w = ccv::prov::kWPhysPred;
      auto src = [&](unsigned q) {
        const unsigned pp = q & ((1u << w) - 1);
        if (pp >= k_.pred.size()) {
          k_.fail("rcu: seq %llu names predicate %u", (unsigned long long)uidSeq(m.tid), pp);
          return 0u;
        }
        const uint32_t v = k_.pred[pp];
        return (q >> w) & 1 ? ~v : v;
      };
      uint32_t a = src(imm0), b = src(imm0 >> (w + 1));
      // register pmov's ps1 repeats its ps0 (OA's rev 396): RCU refuses one
      // whose two sources differ, physical predicate or negate (RA 119).
      if (!std::strcmp(op->name, "PMOV")) {
        const uint32_t fm = (1u << (w + 1)) - 1;
        if ((imm0 & fm) != ((imm0 >> (w + 1)) & fm))
          k_.fail("rcu: seq %llu: pmov's ps1 (%u) is not its ps0 (%u)", (unsigned long long)uidSeq(m.tid),
                  unsigned((imm0 >> (w + 1)) & fm), unsigned(imm0 & fm));
      }
      // arch-pred-srcs: RCU reads DEC's qualifiers ([2:0] and [5:3]) as
      // before TI-1, not OOE's renamed sources; plog's P3 must come out wrong.
      if (k_.brk == "arch-pred-srcs") {
        auto arch = [&](unsigned q) {
          const uint32_t v = k_.pred[q & 3];
          return (q >> 2) & 1 ? ~v : v;
        };
        a = arch(imm0 & 7);
        b = arch((imm0 >> 3) & 7);
      }
      uint32_t v = 0;
      if (!std::strcmp(op->name, "POR")) v = a | b;
      else if (!std::strcmp(op->name, "PAND")) v = a & b;
      else if (!std::strcmp(op->name, "PXOR")) v = a ^ b;
      // pmov: pd = ps0 under its negate; ps1 repeats it and is not read.
      // pmov-negate: RCU inverts ps0's negate, so pd is the complement.
      else if (!std::strcmp(op->name, "PMOV")) v = k_.brk == "pmov-negate" ? ~a : a;
      else k_.fail("rcu: predicate op %s has no semantics here", op->name);
      if (!pwe) k_.fail("rcu: %s without pred_we", op->name);
      k_.pred[ppd] = ((merge ? k_.pred[ppold] : 0u) & ~issue) | (v & issue);
      if (const Record *r = rec(m.tid, "rcu"))
        if (const RegVal *d = r->predDef())
          if (k_.pred[ppd] != d->p)
            k_.fail("rcu: seq %llu P%u = %08x, oracle %08x",
                    (unsigned long long)r->seq, d->idx, k_.pred[ppd], d->p);
      to_ooe_.push_back({kRcuOnlyDone, done(tag), m.tid});
      return;
    }
    // Branches resolve HERE too: the condition is a predicate. The taken
    // lanes are issue mask AND guard; any lane taking it is a redirect.
    if (op->cls == kBranch) {
      Bits d = done(tag);
      put(d, c.rcu_ooe, "branch_taken", active != 0);
      put(d, c.rcu_ooe, "branch_mask", active);
      const Record *r = rec(m.tid, "rcu");
      // A ret's lanes are judged by target below: ccv-sim's record takes every
      // lane at once, the skeleton's ret a target group a pass.
      if (r && r->taken != active && !op->ret)
        k_.fail("rcu: seq %llu branch taken by %08x, oracle %08x",
                (unsigned long long)r->seq, active, r->taken);
      // call writes its link register on the active lanes, as movi does:
      // the next instruction's address, low 32 bits, which OOE put in imm
      // (imm_kind 6; RA-18, RA-30, AR's rev 264). ccv-sim's value checks it.
      if (op->gdst) {
        const RegVal *ld = r ? r->gprDef() : nullptr;
        if (r && !ld) k_.fail("rcu: seq %llu call without its link", (unsigned long long)r->seq);
        for (unsigned l = 0; l != kLanes; ++l)
          if ((active >> l) & 1u && ld && ld->v[l] != imm0) {
            k_.fail("rcu: seq %llu call's link %08x in imm, oracle %08x",
                    (unsigned long long)r->seq, imm0, ld->v[l]);
            break;
          }
        for (unsigned l = 0; l != kLanes; ++l)
          k_.gpr[pd][l] = (active >> l) & 1u ? imm0 : k_.gpr[pold][l];
      }
      // ret (AR-24 (b), OA's revs 222, 223): aux is the lowest active
      // lane's rs, the target's offset in the ret's code window, and
      // branch_mask the active lanes whose rs equals it. OOE redirects those
      // to {PC[47:32], aux} with stay, and the ret re-issues for the
      // rest, a pass per distinct target.
      if (op->ret) {
        // Held, as a lane's checks are: OOE may issue a ret on a load's
        // speculated L1 hit and replay it when the hit does not come, so
        // only a pass's last execution is judged. A pass is its lanes.
        uint32_t tgt = 0, same = 0;
        bool first = true;
        for (unsigned l = 0; l != kLanes; ++l)
          if ((active >> l) & 1u) {
            const uint32_t v = k_.gpr[src[0]][l];
            if (first) { tgt = v; first = false; }
            if (v == tgt) same |= 1u << l;
          }
        // --break ret-held-by-lanes (RI-18) keys a pass by the lanes it
        // returns: a speculated issue on stale data returns other lanes than
        // its replay, so the replay never clears the failure (retmiss).
        const std::string at =
            "rcu ret " + std::to_string(k_.brk == "ret-held-by-lanes" ? same : active);
        k_.executing(at, m.tid);
        put(d, c.rcu_ooe, "branch_mask", same);
        put(d, c.rcu_ooe, "branch_taken", same != 0);
        put(d, c.rcu_ooe, "aux", tgt);
        if (r && same && tgt != uint32_t(r->target))
          k_.failHeld(at, m.tid, "rcu: seq %llu ret to %08x, oracle %08llx", (unsigned long long)r->seq,
                      tgt, (unsigned long long)r->target);
        // A pass returns the lanes ccv-sim's record names as taken (CP-54).
        if (r && same != r->taken)
          k_.failHeld(at, m.tid, "rcu: seq %llu ret pass returns lanes %08x, oracle %08x",
                      (unsigned long long)r->seq, same, r->taken);
      }
      // AR rev 260 (RCU spec rev 20): a branch's or call's outcome rides a
      // cycle ahead too, on the lead fields; a ret's lead is don't-care and
      // stays zero. --break lead-corrupt flips the lead's taken bit.
      if (!op->ret) {
        put(d, c.rcu_ooe, "lead_br_taken", (active != 0) != (k_.brk == "lead-corrupt"));
        put(d, c.rcu_ooe, "lead_br_mask", active);
      }
      to_ooe_.push_back({kRcuOnlyDone, d, m.tid});
      return;
    }

    if (mem) {
      Bits a = msgOf(c.rcu_miu);
      put(a, c.rcu_miu, "rob_tag", tag);
      put(a, c.rcu_miu, "active_mask", active);
      // Register values only: the AGU is MIU's, and the displacement and
      // scale reach it on the memop. The base is per lane (TI-32): an O-30
      // frame pointer differs on every lane. A launch-slot form has none,
      // and its base is don't-care (TI-31). scalar-base: lane 0's base on
      // every lane, the S1 channel's.
      for (unsigned l = 0; l != kLanes; ++l) {
        if (op->base_src >= 0)
          putLane(a, c.rcu_miu, "base_per_lane", l,
                  k_.gpr[src[op->base_src]][k_.brk == "scalar-base" ? 0 : l]);
        if (op->index_src >= 0)
          putLane(a, c.rcu_miu, "index_per_lane", l, k_.gpr[src[op->index_src]][l]);
        // A predicate store's data is its predicate's 32 bits, read here
        // from the predicate file, in lane 0's slot (TI-36).
        if (op->cls == kStore && op->pxfer)
          putLane(a, c.rcu_miu, "store_data", l, l == 0 ? k_.pred[pp] : 0u);
        else if (op->cls == kStore)
          putLane(a, c.rcu_miu, "store_data", l, k_.gpr[src[op->data_src]][l]);
      }
      // On the slot of the memop's lead pipe.
      to_miu_.push_back({groupOf(s) == kSlotP0 ? s - kSlotP0 : 0, a, m.tid});
      // A load's write-back is MIU's echo; RCU remembers nothing of it, and
      // sends no done for either kind: the completion is MIU's (OI-4).
      return;
    }
    // An ALU immediate is substituted into its operand slot here, at
    // register read: lanes never see an immediate, only operands.
    const uint32_t imm = imm0;
    const Bits ctl = laneMsg(m, opc);
    std::vector<Bits> lanes;
    for (unsigned l = 0; l != kLanes; ++l) {
      Bits o = ctl;
      const uint32_t olsb = field(c.rcu_lane, "operand").lsb;
      for (unsigned i = 0; i != op->nsrc; ++i)
        o.set(olsb + 32 * i, 32, k_.gpr[src[i]][l]);
      if (op->alu_imm >= 0) o.set(olsb + 32 * unsigned(op->imm_slot), 32, imm);
      put(o, c.rcu_lane, "sec_pred_bit", (active >> l) & 1u ? kAllSecs : 0u);
      if (op->pdata && k_.brk != "drop-pred-data")
        put(o, c.rcu_lane, "sec_pred_data", (guard >> l) & 1u ? kAllSecs : 0u);
      // The old destination, carried to the lane: an inactive lane returns
      // it as its result (A-33, A-44). Don't-care without merge_en.
      // wrong-merge: the merge value read from the second source, not the
      // old destination; the lanes must refuse it (A-33, A-44).
      put(o, c.rcu_lane, "merge_data",
          !merge ? 0u : k_.gpr[k_.brk == "wrong-merge" ? src[1] : pold][l]);
      lanes.push_back(o);
    }
    std::array<int, kBypOperands> reads;
    reads.fill(-1);
    for (unsigned i = 0; i != op->nsrc; ++i)
      if (!(op->alu_imm >= 0 && int(i) == op->imm_slot)) reads[i] = int(src[i]);
    if (merge) reads[kBypMerge] = int(k_.brk == "wrong-merge" ? src[1] : pold);
    Alu a{tag, op, pd, ppd, pwe, active, m.tid, merge, ppold};
    a.accepted = now_;
    LaneOp lo(std::move(lanes), a);
    inFlight(lo, groupOf(s) == kSlotS0 ? s - kSlotS0 : 0, reads, op->gdst ? int(pd) : -1);
    lane_q_.push_back(std::move(lo));
  }

  /// The copy-only op of a masked load (A-33, A-38): the old destination
  /// through a lane, as merge_data, written back on the inactive lanes only.
  /// It takes the load's rob_tag and produces no done. RCU computes the
  /// active lanes as for any op -- issue mask AND guard -- so the copy and
  /// MIU's write-back, gated by the same mask, split the lanes between them.
  void issueCopy(unsigned s, const Receiver::Msg &m) {
    const Ch &c = ch();
    const unsigned tag = unsigned(get(m.payload, c.ooe_rcu, "rob_tag"));
    const unsigned pd = unsigned(get(m.payload, c.ooe_rcu, "phys_dst"));
    const unsigned pold = unsigned(get(m.payload, c.ooe_rcu, "phys_old_dst"));
    const unsigned pp = issueGuardPred(m.payload, c.ooe_rcu);   // moved (RA 109 (a))
    if (!get(m.payload, c.ooe_rcu, "merge_en"))
      k_.fail("rcu: a copy-only op without merge_en has nothing to copy");
    const uint32_t issue = uint32_t(get(m.payload, c.ooe_rcu, "issue_mask"));
    const uint32_t guard = get(m.payload, c.ooe_rcu, "pred_neg") ? ~k_.pred[pp] : k_.pred[pp];
    const uint32_t active = issue & guard;
    // A predicate-only load's copy (ld.pred, O-62; OA's response TI-36 (b)):
    // the predicate file is RCU's, so RCU merges it here, the new
    // predicate's inactive lanes from the old one's, with no lane trip. The
    // load's write-back takes the active lanes, so the order is free.
    // drop-pred-copy: the copy is dropped, and the inactive lanes keep
    // whatever the fresh predicate held.
    if (get(m.payload, c.ooe_rcu, "pred_we") && pd == ccv::prov::kPhysZero) {
      const unsigned ppd = unsigned(get(m.payload, c.ooe_rcu, "phys_pred_dst"));
      const unsigned ppold = unsigned(get(m.payload, c.ooe_rcu, "phys_pred_old_dst"));
      if (k_.brk != "drop-pred-copy")
        k_.pred[ppd] = (k_.pred[ppd] & active) | (k_.pred[ppold] & ~active);
      k_.hit("pred_copy");
      return;
    }
    // A guarded or masked CAS's copy (A-38) names its pd too: the copy
    // writes the inactive lanes of both destinations, the predicate's here,
    // from its old name, beside the register file. A2 merges the same lanes
    // from the same row (OI-127), so the order is free.
    if (get(m.payload, c.ooe_rcu, "pred_we")) {
      const unsigned ppd = unsigned(get(m.payload, c.ooe_rcu, "phys_pred_dst"));
      const unsigned ppold = unsigned(get(m.payload, c.ooe_rcu, "phys_pred_old_dst"));
      if (ppd == ccv::prov::kPredZero) k_.fail("rcu: a copy-only op writes the zero predicate");
      else k_.pred[ppd] = (k_.pred[ppd] & active) | (k_.pred[ppold] & ~active);
    }
    if (pd == ccv::prov::kPhysZero) k_.fail("rcu: a copy-only op writes the zero register");
    const Bits ctl = laneMsg(m, kOpCopy);
    std::vector<Bits> lanes;
    for (unsigned l = 0; l != kLanes; ++l) {
      Bits o = ctl;
      put(o, c.rcu_lane, "sec_pred_bit", (active >> l) & 1u ? kAllSecs : 0u);
      // copy-from-new: the copy reads the load's fresh destination, not its
      // old one -- a copy onto itself, which keeps nothing.
      put(o, c.rcu_lane, "merge_data", k_.gpr[k_.brk == "copy-from-new" ? pd : pold][l]);
      lanes.push_back(o);
    }
    // late-copy: the copy waits CCV_LAT_LANE cycles before leaving for the
    // lanes, so it lands after the contract OOE wakes the load's readers on.
    // The copy reads its merge_data like any lane op, so a lane producer
    // still in flight is forwarded to it; it writes only the load's inactive
    // lanes, so it is never a producer itself (A-38).
    Alu a{tag, nullptr, pd, 0, false, active, m.tid, true, 0};
    a.copy = true;
    a.accepted = now_;
    LaneOp lo(std::move(lanes), a, k_.brk == "late-copy" ? now_ + ccv::prov::kLatLane : 0);
    std::array<int, kBypOperands> reads;
    reads.fill(-1);
    reads[kBypMerge] = int(k_.brk == "copy-from-new" ? pd : pold);
    inFlight(lo, groupOf(s) == kSlotS0 ? s - kSlotS0 : 0, reads, -1);
    lane_q_.push_back(std::move(lo));
  }

  bool busy() const override {
    return !alu_.empty() || !lane_q_.empty() || !to_ooe_.empty() || !to_miu_.empty() ||
           !mig_.empty() || !rows_out_.empty();
  }
};

// ---- DEC ---------------------------------------------------------------------------

// A wrong-path instruction (FI-7 (1), TI-860): one FET fetched past a branch
// it mispredicts, which ccv-sim never ran, so no record names it. DEC
// decodes it from its bytes alone, by the opcode table's encoding (TI-855):
// the row, and the register, predicate and immediate fields by their
// TableGen names, into a record of the shape ccv-sim's would have, which the
// ordinary decode then reads. Only the rows wrongPathRow() admits: the plain
// ALU and immediate-move classes, one slot, no cross-lane, chwidth, srd or return form; FET
// stops a wrong path at any other. A word no row's encoding claims is no
// instruction (FA re:TI-860, D12 (10)): DEC sends it as F-ILLEGAL.
// Every correct-path instruction of an admitted row is decoded this way
// too and held to its record (Dec::checkEncDecode), so this decode is the
// one the oracle checks wherever it can.
// wrongPathRow() is in stub.h, beside collPred, where the DEC model's own
// decode reads it too (EI re:TI-866).
// FET F15 (17), DEC D12 (18) (FI-10, TI-864, EI re:TI-864): a wrong-class
// word whose encoding is a row wrongPathRow refuses. DEC sends it on as one
// F-ILLEGAL uop, bin wrong_path_refused: the stub here, and the DEC model's
// adapter, which calls this before its decode, so the two cannot disagree.
// Defined past the anonymous namespace (below), so the DEC model's adapter
// links to it (EI re:TI-867).
/// Whether a row's imm operand is signed, by its TableGen type (simm* yes,
/// uimm* no; gen-ops' OpEncOpnd::sign). A row whose imm field backs no
/// operand is taken as signed.
inline bool immSigned(const OpEnc &e) {
  for (unsigned i = 0; i != e.nopnds; ++i)
    if (std::string_view(e.opnds[i].field) == "imm" && e.opnds[i].kind == kOpndImm) return e.opnds[i].sign;
  return true;
}
inline int64_t encSigned(const OpEnc &e, const char *var, uint64_t w) {
  for (unsigned i = 0; i != e.nfields; ++i)
    if (std::string_view(e.fields[i].var) == var) {
      const unsigned n = unsigned(__builtin_popcountll(e.fields[i].mask));
      const uint64_t v = encField(e, var, w);
      return n && n < 64 && (v >> (n - 1) & 1) ? int64_t(v | ~((uint64_t(1) << n) - 1)) : int64_t(v);
    }
  return 0;
}
inline bool encHas(const OpEnc &e, const char *var) {
  for (unsigned i = 0; i != e.nfields; ++i)
    if (std::string_view(e.fields[i].var) == var) return true;
  return false;
}
/// The record a word decodes to, for an admitted row; false otherwise.
/// wp-decode-swap: rs0 and rs1 trade places, which checkEncDecode must catch.
inline bool encRecord(uint64_t word, uint64_t pc, uint32_t mask, uint64_t seq, Record &out,
                      bool swap = false) {
  const OpEnc *e = encOfWord(word);
  if (!e) return false;
  const OpInfo *op = &kOps[e->opcode - 1];
  if (!wrongPathRow(op)) return false;
  const uint64_t w = word & (e->bytes >= 8 ? ~0ull : (1ull << (8 * e->bytes)) - 1);
  out = Record{};
  out.seq = seq;
  out.pc = pc;
  out.size = e->bytes;
  for (unsigned b = 0; b != e->bytes; ++b) out.bytes.push_back(uint8_t(w >> (8 * b)));
  out.mask = mask;
  out.op = op->name;
  out.kind = "advance";
  // The GPR sources, in src_arch order: the row's nsrc of rs0, rs1, rs2 and
  // a compact form's rs, as many as the encoding has; a form with fewer
  // source fields than the op reads (compact rd op= rs, Format J's
  // accumulate) reads rd as well, first. checkEncDecode holds this to
  // every record.
  std::vector<unsigned> g;
  const char *srcs[] = {swap ? "rs1" : "rs0", swap ? "rs0" : "rs1", "rs2", "rs"};
  for (const char *v : srcs)
    if (g.size() < op->nsrc && encHas(*e, v)) g.push_back(unsigned(encField(*e, v, w)));
  if (g.size() < op->nsrc && encHas(*e, "rd")) {
    const unsigned rd = unsigned(encField(*e, "rd", w));
    g.insert(g.begin(), rd);
  }
  for (unsigned i : g) {
    RegVal u;
    u.idx = i;
    out.uses.push_back(u);
  }
  if (encHas(*e, "pq")) {
    const unsigned q = unsigned(encField(*e, "pq", w));
    out.quals.push_back(q);
    if (op->pread) {
      RegVal u;
      u.pred = true;
      u.idx = q & 3u;
      out.uses.push_back(u);
    }
  }
  if (op->gdst && encHas(*e, "rd")) {
    RegVal d;
    d.idx = unsigned(encField(*e, "rd", w));
    out.defs.push_back(d);
  }
  if (op->pwrite && encHas(*e, "pd")) {
    RegVal d;
    d.pred = true;
    d.idx = unsigned(encField(*e, "pd", w));
    out.defs.push_back(d);
  }
  // The one immediate: imm, as its operand type says (MI-221): a simm is
  // sign-extended, a uimm is not (C_ANDI's 4-bit 8-15 are 8-15, as
  // ccv-sim's record says, and so is a shift's amount); pmov's lanemask, a
  // mask.
  if (encHas(*e, "imm"))
    out.imms.push_back(immSigned(*e) ? encSigned(*e, "imm", w) : int64_t(encField(*e, "imm", w)));
  else if (encHas(*e, "lanemask")) out.imms.push_back(int64_t(encField(*e, "lanemask", w)));
  return true;
}


class Dec : public Stub {
public:
  using Stub::Stub;
  const char *kind() const override { return "dec"; }

private:
  std::deque<std::pair<Bits, uint64_t>> q_;
  /// CCV_DEC_HOLD=<warp>:<seq>:<cycles> (AR 395's straggler): DEC holds that
  /// uop, and everything behind it, the cycles given from its arrival at the
  /// queue's head, as rename backpressure would; a demotion that lands
  /// meanwhile leaves it in DEC past OOE's walk. A run mode, not a control:
  /// the run must still match ccv-sim.
  struct Hold { unsigned warp = ~0u; uint64_t seq = 0, cycles = 0, since = 0; bool on = false; };
  Hold hold_ = [] {
    Hold h;
    if (const char *v = std::getenv("CCV_DEC_HOLD")) {
      unsigned long long sq = 0, cy = 0;
      if (std::sscanf(v, "%u:%llu:%llu", &h.warp, &sq, &cy) == 3) { h.seq = sq; h.cycles = cy; }
      else h.warp = ~0u;
    }
    return h;
  }();
  bool holding(const std::pair<Bits, uint64_t> &u) {
    if (hold_.warp == ~0u || unsigned(get(u.first, ch().dec_ooe, "warp_id")) != hold_.warp ||
        uidSeq(u.second) != warpSeq(k_.orcIdx(hold_.warp), hold_.seq))
      return false;
    if (!hold_.on) { hold_.on = true; hold_.since = now_; }
    if (now_ - hold_.since >= hold_.cycles) { hold_.warp = ~0u; return false; }
    k_.hit("dec_hold");
    return true;
  }
  /// A kill drops the killed warps' uops not yet sent to OOE (V-24).
  void onKill(uint32_t mask, unsigned) override {
    for (auto it = q_.begin(); it != q_.end();) {
      const unsigned w = unsigned(get(it->first, ch().dec_ooe, "warp_id"));
      it = mask >> (w & 31) & 1u ? q_.erase(it) : std::next(it);
    }
  }

  void work() override {
    const Ch &c = ch();
    // fet_dec_instr is ordered per binding group; everything taken this
    // cycle landed this cycle, so ascending slot within a group is age order.
    for (unsigned s = 0; s != kChans[c.fet_dec].rate; ++s)
      while (has(c.fet_dec, s)) decode(take(c.fet_dec, s));
    // Up to one uop per slot, in age order into ascending slots, so OOE can
    // recover the order from (arrival, slot).
    for (unsigned s = 0; s != kChans[c.dec_ooe].rate && !q_.empty(); ++s) {
      if (!can(c.dec_ooe, s)) break;
      if (holding(q_.front())) break;
      // An atomic's pair leaves together, in adjacent slots (TI-39: the
      // first comes with credit for its second, which follows it at once).
      const bool first = (get(q_.front().first, c.dec_ooe, "sched_attr") >> kAttrPairFirstBit) & 1u;
      if (first && (s + 1 == kChans[c.dec_ooe].rate || !can(c.dec_ooe, s + 1) || q_.size() < 2)) break;
      send(c.dec_ooe, s, q_.front().first, q_.front().second);
      q_.pop_front();
    }
  }

  /// The wrong-path decode (encRecord) of a correct-path instruction, held
  /// to its record wherever the row is one a wrong path may hold: the same
  /// sources, destinations, guard and immediate. wp-decode-swap: the
  /// decode trades rs0 and rs1, which a two-source op must expose.
  void checkEncDecode(const OpInfo *op, const Record &r, uint64_t word) {
    if (!wrongPathRow(op)) return;
    Record e;
    if (!encRecord(word, r.pc, r.mask, r.seq, e, k_.brk == "wp-decode-swap")) {
      k_.fail("dec: seq %llu %s has no wrong-path decode from its word %012llx (TI-860)",
              (unsigned long long)r.seq, op->name, (unsigned long long)word);
      return;
    }
    bool ok_r = true, ok_e = true;
    const std::vector<unsigned> gr = srcRegs(op, r, 0, ok_r), ge = srcRegs(op, e, 0, ok_e);
    auto idx = [](const RegVal *v) { return v ? int(v->idx) : -1; };
    const char *what = nullptr;
    if (ok_r && (!ok_e || gr != ge)) what = "sources";
    else if (idx(r.gprDef()) != idx(e.gprDef()) && r.kind != "fault") what = "destination";
    else if (idx(r.predDef()) != idx(e.predDef()) && r.kind != "fault") what = "predicate destination";
    else if (idx(r.predUse()) != idx(e.predUse())) what = "predicate source";
    else if ((op->guard || op->pdata) && (r.quals.empty() || e.quals.empty() || r.quals[0] != e.quals[0]))
      what = "guard";
    else if (op->alu_imm >= 0 && size_t(op->alu_imm) < r.imms.size() &&
             (size_t(op->alu_imm) >= e.imms.size() || r.imms[op->alu_imm] != e.imms[op->alu_imm]))
      what = "immediate";
    if (what)
      k_.fail("dec: seq %llu %s's %s by its encoding are not its record's (wrong-path decode, TI-860)",
              (unsigned long long)r.seq, op->name, what);
    else
      k_.hit("wrong_path_decode_checked");
  }

  void decode(const Receiver::Msg &m) {
    const Ch &c = ch();
    const Bits &f = m.payload;
    const unsigned len = 2 * (unsigned(get(f, c.fet_dec, "length")) + 1);
    const uint64_t pc = get(f, c.fet_dec, "pc");
    const uint64_t word = get(f, c.fet_dec, "instr");
    const Record *r = rec(m.tid, "dec");
    Record wrong;
    if (!r && wrongPath(m.tid)) {
      // A wrong-path instruction: decoded from its bytes alone (encRecord).
      // A word no row claims is no instruction: F-ILLEGAL, one fault uop.
      // A row wrongPathRow refuses (memory, control, barrier, collective)
      // is one too, until stage 4 lets those rows' stubs carry it (FET F15
      // (17), FA rev 122; FI-10, TI-864): FET fetches the wrong path freely,
      // past a fault included, where it has nothing of its own to stop on.
      // The uop takes its decode-queue credit as any does, and like every
      // wrong uop only a squash or the fault's kill may end it (retire's
      // check, wrong-path-retire). DEC's model makes the same conversion in
      // its host wrapper, since the class is the oracle's (DEC D12 (18)).
      if (!encRecord(word, pc, uint32_t(get(f, c.fet_dec, "group_mask")), uidSeq(m.tid), wrong)) {
        const bool refused = wrongPathRefused(m.tid, word);
        Bits u = msgOf(c.dec_ooe);
        put(u, c.dec_ooe, "warp_id", get(f, c.fet_dec, "warp_id"));
        put(u, c.dec_ooe, "pc", pc);
        put(u, c.dec_ooe, "group_mask", get(f, c.fet_dec, "group_mask"));
        put(u, c.dec_ooe, "fetch_epoch", get(f, c.fet_dec, "fetch_epoch"));
        put(u, c.dec_ooe, "ilen", unsigned(get(f, c.fet_dec, "length")));
        put(u, c.dec_ooe, "cause", kFaultIllegal);
        // As many fault uops, all the same, as FET counted slots for the
        // word (D11 (9), D12 (20); FI-18 (a)), so each entry returns the
        // credit FET charged. wp-unpadded: one, the old conversion,
        // which leaks a refused multi-slot word's credits.
        const unsigned n = k_.brk == "wp-unpadded" ? 1u : slotsOfWord(word);
        for (unsigned k = 0; k != n; ++k) q_.push_back({u, k ? m.tid | uint64_t(k) << kUidSubLsb : m.tid});
        if (n > 1) k_.hit("wrong_path_fault_padded");
        k_.hit(refused ? "wrong_path_refused" : unclaimedOfWord(word) ? "wrong_path_unclaimed"
                                                                     : "wrong_path_illegal");
        return;
      }
      if (wrong.size != len)
        k_.fail("dec: wrong-path word at %llx is %u bytes by its encoding, FET sent %u",
                (unsigned long long)pc, wrong.size, len);
      k_.hit("wrong_path_decoded");
      r = &wrong;
    }
    if (!r) return;
    // The bytes FETCH delivered -- fetched from testbench memory through the
    // ifill path -- against the bytes ccv-sim executed.
    bool same = len == r->size && pc == r->pc;
    for (unsigned b = 0; b != r->size && same; ++b)
      same = uint8_t(word >> (8 * b)) == r->bytes[b];
    if (!same)
      k_.fail("dec: seq %llu fetched %u bytes at %llx that are not what ccv-sim ran",
              (unsigned long long)r->seq, len, (unsigned long long)pc);
    if (get(f, c.fet_dec, "fetch_fault")) k_.fail("dec: fetch fault");

    // Decode itself is the oracle's: which registers the instruction reads
    // and writes. The table checks the record has the shape the uop can hold.
    const OpInfo *op = opByName(r->op);
    // CCV_DEC_POR_COPY_AS_PMOV=1: DEC decodes a copy, por pd, ps, ps (the
    // pinned compiler's predicate copy, O-20), as register pmov pd, ps, the
    // form OA's rev 396 has RCU execute; no kernel at the pin emits pmov.
    // A run mode, not a control: the result must still be ccv-sim's.
    static const bool por_copy_as_pmov = [] {
      const char *v = std::getenv("CCV_DEC_POR_COPY_AS_PMOV");
      return v && std::string(v) == "1";
    }();
    const OpInfo *named = op;   // before the run mode's substitution
    if (por_copy_as_pmov && op && !std::strcmp(op->name, "POR") && r->quals.size() >= 2 &&
        r->quals[0] == r->quals[1])
      op = opByName("PMOV");
    // DEC's second illegal-instruction obligation, separate from the
    // reserved-field zero checks: srd's selector is a legal field that may
    // hold an unallocated value, so this is a range comparison. Selectors 2,
    // %lanectx (O-64), 3, %privoff (O-83), and 4-7, the clocks (O-97), are
    // allocated; 8-15 are not.
    if (op && op->srd_sel >= 0) {
      const int64_t sel = (r->imms.empty() ? 0 : r->imms[0]) +
                          (k_.brk == "srd-selector" ? 8 : 0);
      op = srdBySel(sel);
      if (!op) {
        k_.fail("dec: seq %llu srd selector %lld is unallocated (a legal field, "
                "an illegal value)", (unsigned long long)r->seq, (long long)sel);
        Bits u = msgOf(c.dec_ooe);
        put(u, c.dec_ooe, "warp_id", get(f, c.fet_dec, "warp_id"));
        put(u, c.dec_ooe, "pc", pc);
        put(u, c.dec_ooe, "cause", kFaultIllegal);
        q_.push_back({u, m.tid});
        return;
      }
    }
    // TI-855: the table's own encoding (kOpEnc, from the pinned compiler's
    // TableGen records) decodes the word ccv-sim ran to the row its record
    // names, an srd's by its selector, and to the length FETCH gave it.
    if (named) {
      if (named->srd_sel >= 0) named = op;
      const uint64_t w = (len >= 8 ? word : word & ((1ull << (8 * len)) - 1)) ^
                         (k_.brk == "enc-word" ? 1ull : 0ull);
      const OpEnc *e = encOfWord(w);
      // A word no row claims may still be one of the compiler's records no
      // row stands for (kOpUnclaimed, D12 (10)): named, as ccv-sim ran it.
      const OpUnclaimed *un = e ? nullptr : unclaimedOfWord(w);
      if (!e || e->opcode != opcodeOf(named) || e->bytes != len)
        k_.fail("dec: seq %llu's word %012llx decodes to %s (%u bytes) by the opcode "
                "table's encoding, but ccv-sim ran %s (%u bytes) (TI-855)",
                (unsigned long long)r->seq, (unsigned long long)w,
                e ? kOps[e->opcode - 1].name : un ? un->rec : "nothing",
                e ? e->bytes : un ? un->bytes : 0u, named->name, len);
    }
    if (r != &wrong) checkEncDecode(op, *r, word);
    Bits u = msgOf(c.dec_ooe);
    put(u, c.dec_ooe, "warp_id", get(f, c.fet_dec, "warp_id"));
    put(u, c.dec_ooe, "pc", pc);
    // FET's group mask and epoch pass through (A-69, A-70).
    put(u, c.dec_ooe, "group_mask", get(f, c.fet_dec, "group_mask"));
    put(u, c.dec_ooe, "final_exit", get(f, c.fet_dec, "final_exit"));
    put(u, c.dec_ooe, "all_waiting", get(f, c.fet_dec, "all_waiting"));   // TI-40
    put(u, c.dec_ooe, "fetch_epoch", get(f, c.fet_dec, "fetch_epoch"));
    if (!op) {
      k_.fail("dec: %s is not in the skeleton's opcode table", r->op.c_str());
      put(u, c.dec_ooe, "cause", kFaultIllegal);
      q_.push_back({u, m.tid});
      return;
    }
    bool g_ok = true;
    const std::vector<unsigned> g = srcRegs(op, *r, 0, g_ok);
    const RegVal *gd = r->gprDef(), *pu = r->predUse(), *pd = r->predDef();
    // A predicate load's record lists the predicates it merges into as
    // uses (its copy reads them, O-62), and a reload of an unchanged value
    // as no def: MIU holds its word to the record's access instead.
    const bool pload = op->pxfer && op->cls == kLoad;
    const bool pu_ok = bool(pu) == op->pread || pload;
    const bool pd_ok = bool(pd) == op->pwrite || pload;
    // A faulting instruction (ccv-sim's fault record) wrote nothing, so its
    // record names no destination; it never retires, so none is needed.
    // A chwidth writes its register whether or not the value changes: the
    // record has a def only when a widening cleared set bits (AR-24 (c)).
    const bool gd_ok = bool(gd) == op->gdst || (r->kind == "fault" && !gd) || op->chw;
    if (!g_ok || !gd_ok || !pu_ok || !pd_ok)
      k_.fail("dec: seq %llu %s has an operand shape the table does not",
              (unsigned long long)r->seq, op->name);
    const unsigned dst = op->chw ? g[0] : gd ? gd->idx : 0;
    // The guard and the predicate destination are separate fields, as they
    // are in the encoding (Format C: qualifier [29:27], destination [31:30]),
    // so @P0 setp P1 is one uop (Q-21).
    unsigned pguard = 0, pneg = 0;
    if (op->guard || op->pdata) {
      // The qualifier is quals[0]: [1:0] the predicate, [2] negate. vadd's
      // branch is @!P0, and the index alone would resolve it backwards.
      if (r->quals.empty()) k_.fail("dec: seq %llu has no guard qualifier",
                                    (unsigned long long)r->seq);
      else { pguard = r->quals[0] & 3; pneg = (r->quals[0] >> 2) & 1; }
    }
    // A guarded arrive (OA 617): under CCV_BAR_RELEASE it cannot be one
    // barrier-and-memop uop, since its guard lanes come back only on RCU's
    // done. No kernel the compiler emits has one, so DEC refuses it rather
    // than cracking it into a fence and an arrive. guarded-arrive: DEC
    // reads every arrive as guarded, so the refusal must fire on each.
    if (releaseFence(op) && (!r->quals.empty() || k_.brk == "guarded-arrive"))
      k_.fail("dec: seq %llu is a guarded bar.arrive, which DEC refuses under CCV_BAR_RELEASE (OA 617)",
              (unsigned long long)r->seq);
    unsigned pdst = pd ? pd->idx : 0;
    // The old single field: the destination named by the guard.
    if (k_.brk == "conflate-pred" && pd && op->guard) pdst = pguard;
    put(u, c.dec_ooe, "uop_class", op->cls);
    // attr-store-as-load: DEC tells OOE a store is a load (A-66's control).
    uint32_t attr = schedAttrOf(op);
    if (k_.brk == "attr-store-as-load" && op->cls == kStore)
      attr &= ~(3u << 7);
    // attr-coll-as-rcu: DEC gives a cross-lane op lat_class 0, RCU's, not
    // the warp-collective 5 (AR's rev 259).
    if (k_.brk == "attr-coll-as-rcu" && op->cross) attr = (attr & ~7u) | kLatRcu;
    // nop-real-op: DEC gives a real op, the C_ADD whose sum is stored,
    // serial 5, C_RECONV's no-op (RA-16 (f), OA's rev 393): OOE completes
    // it at rename and it never runs.
    if (k_.brk == "nop-real-op" && !std::strcmp(op->name, "C_ADD"))
      attr = (attr & ~(7u << 3)) | kSerNop << 3;
    put(u, c.dec_ooe, "sched_attr", attr);
    // What OOE schedules and renames on instead of opcode (A-75, TI-1).
    // drop-src-valid: DEC calls a two-source op's second source unread, so
    // OOE neither renames nor waits on it.
    unsigned sv = srcValidOf(op);
    if (k_.brk == "drop-src-valid" && op->nsrc == 2 && op->cls == kAlu) sv &= ~2u;
    put(u, c.dec_ooe, "src_valid", sv);
    put(u, c.dec_ooe, "pred_use", predUseOf(op));
    // lanectx-literal: srd #2's imm_kind sent as a literal, so OOE substitutes
    // no context, and the lanes refuse the value.
    // call-link-literal: a call's imm_kind 6 (RA-18) sent as a literal, so
    // OOE leaves the branch offset in imm and RCU writes that as the link.
    put(u, c.dec_ooe, "imm_kind",
        (k_.brk == "lanectx-literal" && immKindOf(op) == kImmLaneCtx) ||
                (k_.brk == "call-link-literal" && immKindOf(op) == kImmCallLink)
            ? kImmLiteral : immKindOf(op));
    // fmt_rsv and fmt_opnd stay 0: no op in the skeleton's table has an FP
    // format field, so none can raise F-FORMAT (OI-57).
    // The memop's fields are DEC's to decode too (A-68); OOE copies them to
    // MIU unexamined. 0xF is OOE's bulk discard, never DEC's (V-52).
    if (op->cls == kLoad || op->cls == kStore || op->cls == kAtomic) {
      // A predicate transfer's own codes (TI-36): MIU forms its one address
      // from lane 0 and moves a predicate's word, not lanes' data. An
      // atomic's mem_op is OOE's to write, 2 and 3 per step (AR-21); DEC's
      // is 0, which OOE replaces.
      const unsigned mop = op->pxfer ? (op->cls == kStore ? kMemPredStore : kMemPredLoad)
                                     : op->cls == kStore ? kMemStore : kMemLoad;
      if (mop == kMemBulkDiscard || mop == kMemAtomicRead || mop == kMemAtomicWrite)
        k_.fail("dec: mem_op %x is OOE's to generate (V-52, V-72)", mop);
      put(u, c.dec_ooe, "mem_op", mop);
      put(u, c.dec_ooe, "space", op->shared ? kSpaceShared : kSpaceGlobal);
      // ordering-on-load: DEC's table gives a load an ordering, which only a
      // fence may carry (IS-11): asserted on DEC's output, as V-52 is.
      // memop-ordering: the same, from a DEC without that assertion, so the
      // ordering reaches MIU on the memop: MIU refuses it.
      const bool bad_ord = (k_.brk == "ordering-on-load" || k_.brk == "memop-ordering") && op->cls == kLoad;
      const unsigned ord = bad_ord ? 1 : 0;
      const uint32_t sa = schedAttrOf(op);
      if (ord != 0 && k_.brk != "memop-ordering" && !(attrMem(sa) && attrMemKind(sa) == kMemKFence))
        k_.fail("dec: pc 0x%llx has ordering %u but is not a fence",
                (unsigned long long)pc, ord);
      put(u, c.dec_ooe, "ordering", ord);
    } else if (op->cls == kFence) {
      // A fence (IS-11): its encoded ordering, scope [2:0] and ordering
      // [4:3], is the one memop field it carries; it moves no data.
      put(u, c.dec_ooe, "mem_op", kMemFence);
      put(u, c.dec_ooe, "space", kSpaceGlobal);
      put(u, c.dec_ooe, "ordering", r->imms.empty() ? 0u : unsigned(r->imms[0]));
    } else if (releaseFence(op)) {
      // A barrier arrive is also a CTA-scope release fence (AR-505, MA-68
      // option A): a fence's memop, as above, its ordering fixed, not
      // encoded (scope 0 CTA, ordering 2 release). Its immediate stays the
      // barrier id, below.
      put(u, c.dec_ooe, "mem_op", kMemFence);
      put(u, c.dec_ooe, "space", kSpaceGlobal);
      put(u, c.dec_ooe, "ordering", kArriveOrdering);
    }
    put(u, c.dec_ooe, "opcode", opcodeOf(op));
    // Three source fields: Format A's rs2 is an independent source (mad.lo's
    // and dp4's accumulator input), with rd independent of it.
    put(u, c.dec_ooe, "src_arch",
        ((g.size() > 0 ? g[0] : 0u) << 4) | (g.size() > 1 ? g[1] : 0u));
    put(u, c.dec_ooe, "src2_arch", g.size() > 2 ? g[2] : 0u);
    put(u, c.dec_ooe, "dst_arch", dst);
    // The uop's one immediate: the displacement for a memory op, else the ALU
    // immediate. The scale enable rides beside it.
    auto immOf = [&](int8_t k) -> int64_t {
      if (k < 0) return 0;
      if (size_t(k) >= r->imms.size()) {
        k_.fail("dec: seq %llu %s has no immediate %d", (unsigned long long)r->seq,
                op->name, k);
        return 0;
      }
      return r->imms[k];
    };
    uint32_t imm = uint32_t(op->disp_imm >= 0 ? immOf(op->disp_imm) : immOf(op->alu_imm));
    if (op->cls == kBranch) {
      // A branch's imm is its architectural offset, in halfwords from the
      // next instruction; the length rides beside it in ilen, and OOE
      // computes the target (arch open A-8).
      imm = uint32_t(immOf(0));
    } else if (collPred(op)) {
      // vote.any, vote.all and ballot (O-85): their one predicate source
      // rides in imm as predicate logic's first does, for OOE to rename
      // (TI rev 284); the second field repeats it, so no other predicate
      // is named.
      if (r->quals.size() < 2) k_.fail("dec: seq %llu %s without its predicate source",
                                       (unsigned long long)r->seq, op->name);
      else imm = (r->quals[1] & 7) | ((r->quals[1] & 7) << 3);
    } else if (op->cls == kPredLogic) {
      // Predicate logic executes in RCU (O-33, round 16). Its two source
      // qualifiers ride in imm: [2:0] ps0, [5:3] ps1.
      if (r->quals.size() < 2) k_.fail("dec: seq %llu predicate logic without two sources",
                                       (unsigned long long)r->seq);
      else if (!std::strcmp(op->name, "PMOV"))   // ps1 = ps0 (OA's rev 396)
        // pmov-ps1: DEC sends ps1 with ps0's negate flipped; RCU must refuse
        // it (RA 119).
        imm = (r->quals[0] & 7) | (((r->quals[0] & 7) ^ (k_.brk == "pmov-ps1" ? 4u : 0u)) << 3);
      else imm = (r->quals[0] & 7) | ((r->quals[1] & 7) << 3);
    } else if (op->cls == kBarInit) {
      // bar.init #id, n (TI-862 (9)): the encoding's operand bits, id in
      // [5:0] and the count in [15:6], OOE's to report as kind 7 (OI-425).
      imm = (uint32_t(immOf(0)) & 63u) | (uint32_t(immOf(1)) & 1023u) << 6;
    } else if (isBarrier(op)) {
      // bar.arrive, bar.wait and bar.wait.phase: the barrier id, OOE's to
      // report (TI-40).
      imm = uint32_t(immOf(0));
    } else if (op->chw) {
      // chwidth: the width code, which rename commits for its register when
      // the uop retires (OOE's committed table, OI-57).
      imm = uint32_t(immOf(op->chw == 2 ? 1 : 0)) & 3u;
    } else if (op->srd_sel >= 4) {
      // srd 4-7, the clocks (O-97): staged as the literal 0 (imm_kind 0),
      // ccv-sim's value (CP-96), until OOE substitutes CRU's counter word
      // under an imm_kind of its own (TI-802 part B).
      imm = 0;
    }
    put(u, c.dec_ooe, "imm", imm);
    put(u, c.dec_ooe, "ilen", r->size / 2 - 1);
    put(u, c.dec_ooe, "pred_neg", pneg);
    put(u, c.dec_ooe, "scale_en", immOf(op->scale_imm) != 0);
    // The launch-slot form (O-45; TI-31): its slot, an immediate where the
    // base register would be, for MIU's window table.
    if (op->slot_imm >= 0) {
      put(u, c.dec_ooe, "slot_form", 1);
      put(u, c.dec_ooe, "arg_slot", uint32_t(immOf(op->slot_imm)) & 15u);
    }
    // The interleaved local form (O-69; IS-19): no base, imm the offset b.
    if (op->local) put(u, c.dec_ooe, "local_form", 1);
    // O-80: a sized form's transfer and sign, from the table (OOE never
    // decodes the opcode, A-66). xfer-unsigned: every sized load zero-fills.
    put(u, c.dec_ooe, "xfer_size", xferOf(op));
    put(u, c.dec_ooe, "xfer_signed", xferSigned(op) && k_.brk != "xfer-unsigned");
    put(u, c.dec_ooe, "pred_guard", pguard);
    put(u, c.dec_ooe, "pred_dst", pdst);
    put(u, c.dec_ooe, "pred_we", pd != nullptr);
    // FET's checkpoint and prediction pass through on a branch (A-42).
    put(u, c.dec_ooe, "checkpoint_id", get(f, c.fet_dec, "checkpoint_id"));
    put(u, c.dec_ooe, "pred_taken", get(f, c.fet_dec, "pred_taken"));
    if (op->chw == 2) {
      // chwidth.multi cracks (AR-24 (c), until OA rules on one masked uop):
      // a chwidth per register of its mask, ascending, each its register's
      // source and destination, sharing the instruction's id but for sub.
      // The hold sits on the last sibling only, one drain as O-6 intends; the
      // earlier ones commit their widths at retire without it (OA's rev 222).
      for (unsigned k = 0; k != r->uops(); ++k) {
        const unsigned reg = r->chwReg(k);
        Bits v = u;
        put(v, c.dec_ooe, "src_arch", reg << 4);
        put(v, c.dec_ooe, "dst_arch", reg);
        if (k + 1 != r->uops()) {
          const uint32_t sa = schedAttrOf(op);
          put(v, c.dec_ooe, "sched_attr",
              (sa & ~(7u << 3)) | (kSerNone << 3) | 1u << kAttrCommitWidthBit);
        }
        q_.push_back({v, m.tid | uint64_t(k) << kUidSubLsb});
      }
      return;
    }
    if (op->cls == kAtomic) {
      // An atomic is two decode slots, a pair under one id (OI-80 (d), DA
      // tab rev 94; TI-39): the first carries the address, rbase and
      // rindex, with the memop's fields; the second rs and rd. OOE renames
      // them as one entry and splits it into A1, A2 and A3 (AR-21).
      // atom-one-slot: sent as one slot, unpaired; OOE refuses it (OI-80).
      const uint32_t sa = schedAttrOf(op);
      if (k_.brk == "atom-one-slot") {
        q_.push_back({u, m.tid});
        return;
      }
      Bits a1 = u, a2 = u;
      put(a1, c.dec_ooe, "src_arch", (g[0] << 4) | g[1]);
      put(a1, c.dec_ooe, "src2_arch", 0);
      put(a1, c.dec_ooe, "src_valid", 3);
      put(a1, c.dec_ooe, "dst_arch", 0);
      put(a1, c.dec_ooe, "sched_attr", (sa & ~(1u << 10)) | 1u << kAttrPairFirstBit);
      put(a2, c.dec_ooe, "src_arch", g[2] << 4);
      put(a2, c.dec_ooe, "src2_arch", 0);
      put(a2, c.dec_ooe, "src_valid", 1);
      put(a2, c.dec_ooe, "sched_attr", sa | 1u << kAttrPairSecondBit);
      if (isCas(op)) {
        // A CAS (OI-127; TI rev 366): the second slot carries rs_cmp and
        // rs_swap, and pd beside rd; the first carries no destination.
        // cas-pd-first: pd rides the first slot instead, which OOE's join
        // does not read, so A2 issues without it.
        const bool first_pd = k_.brk == "cas-pd-first";
        put(a2, c.dec_ooe, "src_arch", (g[2] << 4) | g[3]);
        put(a2, c.dec_ooe, "src_valid", 3);
        put(a1, c.dec_ooe, "sched_attr", (sa & ~(3u << 9)) | 1u << kAttrPairFirstBit);
        put(first_pd ? a2 : a1, c.dec_ooe, "pred_we", 0);
        put(first_pd ? a2 : a1, c.dec_ooe, "pred_dst", 0);
      }
      q_.push_back({a1, m.tid});
      q_.push_back({a2, m.tid});
      k_.hit("atomic_pair");
      return;
    }
    if (op->pxfer) {
      // A predicate transfer cracks (TI-36): one uop per predicate of its
      // mask, ascending, uop k moving Pk's word, the frame's word k at
      // disp + 4k, Pk its destination (ld.pred) or its data (st.pred). The
      // uops share the instruction's id but for its sub field. The frame is
      // 16-byte aligned, so a fault any word raises the first raises too,
      // and the instruction stays precise (AR's response TI-36).
      const int64_t disp = immOf(op->disp_imm);
      for (unsigned k = 0; k != r->uops(); ++k) {
        const unsigned p = r->xferPred(k);
        Bits v = u;
        put(v, c.dec_ooe, "imm", uint32_t(disp + 4 * int64_t(p)));
        if (op->cls == kLoad) {
          put(v, c.dec_ooe, "pred_dst", p);
          put(v, c.dec_ooe, "pred_we", 1);
        } else {
          put(v, c.dec_ooe, "pred_guard", p);
          put(v, c.dec_ooe, "pred_neg", 0);
        }
        q_.push_back({v, m.tid | uint64_t(k) << kUidSubLsb});
      }
      return;
    }
    q_.push_back({u, m.tid});
  }

  bool busy() const override { return !q_.empty(); }
};

// ---- FET: trace-driven fetch -------------------------------------------------------
//
// FET picks what it fetches (IS-17 (b), FET spec rev 16): it holds each
// lane's PC, the lanes not yet exited and O-60's fairness pointer and
// counter, and every fetch issues the group min-PC and the fairness rule
// choose. Groups are the lanes with equal PCs: a divergent branch splits
// them at its redirect, and they reconverge when their PCs meet. Each pick
// is checked against ccv-sim's record, whose order is the same rule at
// CCV_FAIR_N (gen-oracle passes it), so the oracle checks the pick and
// never makes it. What the oracle still decides is whether FET will
// mispredict a branch. Past one it does, FET fetches the wrong path its
// prediction names, by the encoding alone (fetchWrong; TI-860), until the
// redirect (docs/coverage.md, item 1). The BYTES are read out of lines
// fetched through ITLB and the ifill path.

class Fet : public Stub {
public:
  Fet(int inst, Kernel &k) : Stub(inst, k), ids_(ch().fet_mlc) {}
  const char *kind() const override { return "fet"; }

private:
  /// An instruction's decode slots, from the generated table's `slots`
  /// (slotsOf; FA-5, TI-836), held to the oracle's own count, Record::uops,
  /// which DEC's crack follows: a row whose slots drift from the crack fails
  /// here. slots-one: every row reads as ONE, which an atomic must catch.
  unsigned slots(const Record &r) {
    const OpInfo *op = opByName(r.op);
    if (!op) return r.uops();
    const unsigned n = k_.brk == "slots-one" ? 1u : slotsOf(op, r);
    if (n != r.uops())
      k_.fail("fet: %s's slots %u, the crack's %u (ops.json slots, TI-836)", r.op.c_str(), n,
              r.uops());
    else if (n > 1)
      k_.hit("fet_slots_multi");
    return n;
  }
  static constexpr uint64_t kPage = uint64_t(1) << ccv::kLPageShift;   // CCV_L_PAGE_SHIFT (64 KiB; MA-15)
  std::map<uint64_t, uint64_t> page_;       ///< virtual page -> physical page
  /// A check, not a decision: code_bounds on a launch or a restore names the
  /// first and last page of the code ccv-sim ran (F7, FA-31 (1)-(2)).
  void checkBounds(unsigned w, const Bits &m, unsigned ch, const char *what) {
    const unsigned o = k_.orcIdx(w);
    if (o >= k_.orcs.size()) return;
    const Oracle &r = k_.orcs[o];
    const FieldDesc &cb = field(ch, "code_bounds");
    const unsigned vw = cb.width / 2, sh = ccv::kAddrBits - vw;
    const uint64_t mk = (uint64_t(1) << vw) - 1;
    const uint64_t lo = m.get(cb.lsb, vw), hi = m.get(cb.lsb + vw, vw);
    const uint64_t elo = (r.code_base >> sh) & mk,
                   ehi = ((r.code_base + (r.code.empty() ? 0 : r.code.size() - 1)) >> sh) & mk;
    if (lo != elo || hi != ehi)
      k_.fail("fet: warp %u's %s names code pages %llx..%llx; its code is on %llx..%llx (F7)", w, what,
              (unsigned long long)lo, (unsigned long long)hi, (unsigned long long)elo, (unsigned long long)ehi);
    else k_.hit("fet_code_bounds");
  }
  std::set<uint64_t> itlb_wait_;
  std::map<uint64_t, Line> line_;           ///< by virtual line address
  IdPool ids_;
  std::map<unsigned, uint64_t> ifill_wait_; ///< virtual line, by req_id
  std::deque<Q> fills_, itlbs_;
  static constexpr unsigned kCkpts = ccv::prov::kBrCkpts;
  static_assert(kCkpts <= 64, "FET's checkpoint timestamps hold 64");
  /// A launched warp, by warp_id: its place in its own oracle stream, its
  /// tier-1 slot (A-65), and its checkpoints, which are live and in what
  /// order they were taken, so a redirect can free the one it restores and
  /// every younger one. Warps fetch side by side, each in its slot's binding
  /// group of ccv_fet_dec_instr; the ITLB and the fills are shared.
  struct Warp {
    bool launched = false;
    /// The oracle it runs (WI-26 (1)): the host's binding of its context,
    /// taken at its launch and restore, kept past its free for this stub's
    /// own bookkeeping. Its instructions' identities carry it (warpSeq).
    unsigned orc = ~0u;
    size_t next = 0;
    unsigned tier1 = 0;   ///< kNoSlot once another warp takes it
    uint32_t live = 0;
    std::deque<unsigned> taken_order;
    std::map<uint64_t, unsigned> ckpt_of;   ///< checkpoint, by branch seq
    uint64_t ckpt_at[64] = {};              ///< cycle each checkpoint was taken (AR-24)
    bool await_redirect = false;            ///< fetched a branch it mispredicts
    /// Its wrong path (FI-7 (1), TI-860): until the redirect, FET fetches on
    /// at the path it predicted, from lines it holds, by the encoding alone.
    bool wp_on = false;
    uint64_t wp_pc = 0;
    uint32_t wp_mask = 0;
    unsigned wp_n = 0;                      ///< decode slots on it so far (FI-18 (a))
    /// Lanes at a barrier wait (TI-40), out of the pick: bar_parked, those
    /// ccv-sim blocked before the wait is fetched, until their passing wait;
    /// syu_parked, a diverged wait's, fetched, until SYU answers it.
    uint32_t bar_parked = 0, syu_parked = 0;
    /// The lanes of syu_parked a timed or monitored wait parked (FI-16):
    /// SYU's demote (S7 op 2) drops them, so a demotion unparks them and
    /// the restored warp runs its wait again (FA-13 (3), F8; SI's TI-892).
    uint32_t timed_parked = 0;
    /// Decode-queue credits (TI-46 (b), DA tab rev 96): slots this warp may
    /// still put in flight to OOE's decode queue, signed, since an oversize
    /// instruction borrows from full credits. held: past a converged wait it
    /// marked for OOE's hold, fetching at most CCV_P_HELD_AHEAD slots (ahead)
    /// and never borrowing, until OOE's released bit or a rewind beat.
    int credits = int(ccv::prov::kDecqWarpMax);
    bool held = false;
    unsigned ahead = 0;
    uint64_t held_seq = 0;   ///< the held wait's record index
    size_t tries_for = SIZE_MAX;            ///< the record whose tries are applied
    uint32_t runnable() const { return lanes & ~(bar_parked | syu_parked); }
    bool stopped = false;                   ///< an epoch notice: demoted or killed
    bool restoring = false;                 ///< RAU's restore command, PCs to come
    /// Lanes OOE's rewind beats set, and to what (TI-24 (3)): the stub's
    /// fetch order is the oracle's, so it keeps per-lane PCs only for this.
    uint32_t rewound = 0;
    std::array<uint64_t, kLanes> lane_pc{};
    uint64_t boundary_tid = 0;              ///< the oldest beat's uop (trace-only)
    /// The divergence state (IS-17 (b)): each lane's PC, the lanes not yet
    /// exited, and the fairness rule's pointer and counter (O-60).
    std::array<uint64_t, kLanes> pc{};
    uint32_t lanes = 0;   ///< live lanes: not yet exited
    unsigned fair_ptr = 0, fair_cnt = 0;
    /// The live lanes before each record's pick, by record (trace-only):
    /// FET clears a group's lanes when it fetches its exit, ahead of
    /// retirement, and after a demotion's beats its mask must equal the
    /// boundary's (AR's response TI-27 (b)), which this checks.
    std::vector<uint32_t> lanes_at;
    bool marked = false;     ///< early-mark: one exit already marked final
    bool restored = false;   ///< restored at least once: its order may leave ccv-sim's (TI-27 (c))
    uint32_t br_mask = 0;   ///< a branch FET mispredicts: its group, until the redirect
    unsigned br_len = 0;    ///< its length: a ret's staying lanes go back by it
    uint64_t br_next = 0;   ///< and the group's fall-through
  };
  std::map<unsigned, Warp> warps_;
  /// A kill (V-24): the killed warps fetch no more. Each keeps its tier-1
  /// slot and its checkpoints until OOE's epoch notice for it, which
  /// resets them (OA 436, AR 385; FET spec rev 49): a checkpoint free OOE
  /// sent before that notice still finds its checkpoint live (V-46, no
  /// exception), and FET acks the kill only once every killed warp's
  /// notice is in. Control fet-reset-on-kill: the slot goes at the kill,
  /// as before, and such a free finds nothing live.
  /// A warp whose every lane has exited holds no slot OOE will send a
  /// notice for once RAU frees it, and FET never sees that free (its slot
  /// is cleared only when another warp takes it), so FET does not wait on
  /// it (WI re:MI-149 (1): a machine check's all-ones mask named exited,
  /// freed warps and FET waited on them to the cycle cap). Nor on a warp
  /// demoted before the kill (below). Control fet-kill-waits-exited: it
  /// waits on both again.
  void onKill(uint32_t mask, unsigned) override {
    // A killed warp's open restore beats drop, as PCA drops its rows, and
    // its demotion beats still queued are cancelled (PI-31; FI's terms).
    for (unsigned b = 0; b != 32; ++b)
      if (mask >> b & 1u) pca_in_.drop(b);
    for (auto it = pca_q_.begin(); it != pca_q_.end();)
      it = mask >> (it->w & 31) & 1u ? pca_q_.erase(it) : std::next(it);
    for (auto &w : warps_)
      if (mask >> (w.first & 31) & 1u) {
        // Demoted before the kill: its epoch notice came at the demotion and
        // OOE holds nothing of it, so none comes for the kill (provswap under
        // the RAU model, WI re:MI-150). Restoring warps still wait.
        const bool demoted = w.second.stopped && !w.second.restoring;
        w.second.stopped = true;
        w.second.await_redirect = w.second.wp_on = false;
        if (k_.brk == "fet-reset-on-kill" || w.second.tier1 == kNoSlot) w.second.tier1 = kNoSlot;
        else if (k_.brk == "fet-kill-waits-exited") kill_wait_ |= 1u << (w.first & 31);
        else if (demoted) { w.second.tier1 = kNoSlot; w.second.live = 0; k_.hit("fet_kill_demoted"); }
        else if (w.second.lanes) kill_wait_ |= 1u << (w.first & 31);
        else k_.hit("fet_kill_exited");
      }
  }
  uint32_t kill_wait_ = 0;   ///< killed warps whose epoch notice FET awaits
  bool killQuiet(uint32_t mask) const override { return !busy() && !(kill_wait_ & mask); }
  /// CCV_FAIR_N, which ccv-sim's -fairness must equal (gen-oracle). The N
  /// sweep sets both through CCV_FAIR_N; 0 is strict min-PC, the rule off.
  /// CCV_FET_PERFECT=1 (AR-24): perfect fetch. A branch every lane it
  /// issues on takes is predicted taken, and FET moves its lanes to the
  /// target itself, so OOE sees the prediction right and raises no redirect
  /// (V-41): the run's front end costs nothing but checkpoints. A branch
  /// that splits its group still mispredicts. The gap to today's run is what
  /// prediction, return-address prediction (PF-36) and the checkpoints
  /// (PF-17) are worth. The oracle decides the direction here: a knob for a
  /// bound, never the default.
  const bool perfect_ = getenv("CCV_FET_PERFECT") && std::string(getenv("CCV_FET_PERFECT")) == "1";
  const unsigned fair_n_ = getenv("CCV_FAIR_N") ? unsigned(std::strtoul(getenv("CCV_FAIR_N"), nullptr, 0))
                                                : ccv::prov::kFairN;
  /// One pick: the group's PC and lanes, and the fairness state after it.
  struct Pick { uint64_t pc = 0; uint32_t mask = 0; unsigned ptr = 0, cnt = 0; bool fair = false; };
  /// FET's pick for a warp, as the FET spec states it: the lowest PC among
  /// live lanes, except that once lane r's group has gone N picks without
  /// issuing, the pick is that group. Its issue, either way, restarts the
  /// count and moves r to the next live lane. A lane at a barrier wait is
  /// not runnable (TI-40); no lane sleeps in these kernels.
  Pick pick(const Warp &x) const {
    Pick p;
    p.ptr = x.fair_ptr;
    p.cnt = x.fair_cnt;
    // Lanes at a barrier wait are not runnable (TI-40), as in ccv-sim: the
    // pick and lane r are among the rest; the pointer moves over live lanes.
    const uint32_t run = x.runnable();
    if (!run) return p;
    p.pc = UINT64_MAX;
    for (unsigned l = 0; l != kLanes; ++l)
      if (run >> l & 1u) p.pc = std::min(p.pc, x.pc[l]);
    const unsigned n = k_.brk == "fair-off" ? 0 : k_.brk == "fair-late" ? fair_n_ + 1 : fair_n_;
    if (n) {
      unsigned r = p.ptr;
      while (!(run >> r & 1u)) r = (r + 1) % kLanes;
      bool served = x.pc[r] == p.pc;
      if (!served && ++p.cnt == n) { p.pc = x.pc[r]; served = p.fair = true; }
      if (served) {
        p.cnt = 0;
        p.ptr = (r + 1) % kLanes;
        while (!(x.lanes >> p.ptr & 1u)) p.ptr = (p.ptr + 1) % kLanes;
      }
    }
    for (unsigned l = 0; l != kLanes; ++l)
      if ((run >> l & 1u) && x.pc[l] == p.pc) p.mask |= 1u << l;
    return p;
  }
  /// The fairness state after issuing a given group, by the same rule: the
  /// counter restarts if it holds lane r, and otherwise counts, up to N.
  Pick issued(const Warp &x, uint64_t pc, uint32_t mask) const {
    Pick p;
    p.pc = pc;
    p.mask = mask;
    p.ptr = x.fair_ptr;
    p.cnt = x.fair_cnt;
    if (fair_n_ && x.runnable()) {
      unsigned r = p.ptr;
      while (!(x.runnable() >> r & 1u)) r = (r + 1) % kLanes;
      if (mask >> r & 1u) {
        p.cnt = 0;
        p.ptr = (r + 1) % kLanes;
        while (!(x.lanes >> p.ptr & 1u)) p.ptr = (p.ptr + 1) % kLanes;
      } else {
        p.cnt = std::min(p.cnt + 1, fair_n_);
      }
    }
    return p;
  }
  /// The warp's groups: its live lanes' distinct PCs.
  static unsigned groups(const Warp &x) {
    std::set<uint64_t> g;
    for (unsigned l = 0; l != kLanes; ++l)
      if (x.lanes >> l & 1u) g.insert(x.pc[l]);
    return unsigned(g.size());
  }
  static constexpr unsigned kNoSlot = ~0u;
  /// The records of the oracle a warp runs: none before its launch.
  const std::vector<Record> &recsOf(const Warp &x) const {
    static const std::vector<Record> none;
    return x.orc < k_.orcs.size() ? k_.orcs[x.orc].recs : none;
  }
  /// A warp takes a tier-1 slot, at launch or restore. Whoever held it,
  /// exited or parked, holds it no longer, so a checkpoint free for the
  /// slot reaches the warp in it now.
  void take_slot(Warp &x, unsigned slot) {
    for (auto &w : warps_)
      if (&w.second != &x && w.second.tier1 == slot) w.second.tier1 = kNoSlot;
    x.tier1 = slot;
  }
  // Each warp's fetch epoch, by warp_id, as OOE last sent it (A-70, A-74).
  // FET advances nothing itself, and never resets it at launch.
  unsigned epoch_[32] = {};
  static constexpr unsigned kEpochs = 1u << ccv::prov::kWFetchEpoch;
  bool stale_next_ = false, stale_done_ = false;   ///< stale-epoch control
  /// PCs out to PCA, in beats (FA-8): the packed state, where it resumes,
  /// the warp and the next beat.
  struct MigOut { Bits packed; uint64_t at; unsigned w; unsigned beat; };
  std::deque<MigOut> pca_q_;
  ccv::mig::Gather pca_in_;                         ///< a restore's beats from PCA
  std::vector<unsigned> mig_wait_;                  ///< demotions waiting on full credits (AR 395)

  void work() override {
    const Ch &c = ch();
    if (has(c.rau_fet, 0)) {
      Receiver::Msg m = take(c.rau_fet, 0);
      const unsigned w = unsigned(get(m.payload, c.rau_fet, "warp_id"));
      const uint64_t start = get(m.payload, c.rau_fet, "start_pc");
      const unsigned o = k_.orcIdx(w);
      checkBounds(w, m.payload, c.rau_fet, "launch");
      if (o >= k_.orcs.size()) {
        k_.fail("fet: a launch of warp %u, which ccv-sim never ran", w);
      } else {
        const auto &recs = k_.orcs[o].recs;
        if (recs.empty() || start != recs[0].pc)
          k_.fail("fet: warp %u launches at %llx, but ccv-sim began elsewhere", w,
                  (unsigned long long)start);
        // A context a later CTA reuses starts afresh (with the RAU stub a
        // context runs one oracle for life, so this never happens there).
        if (warps_.count(w) && warps_[w].orc != ~0u && warps_[w].orc != o) warps_[w] = Warp();
        Warp &x = warps_[w];
        x.orc = o;
        x.launched = true;
        take_slot(x, unsigned(get(m.payload, c.rau_fet, "tier1_id")));   // A-65
        // Every live lane starts at the entry: the lanes are RAU's, from the
        // CTA's thread count (AR's response TI-27 (a)).
        x.pc.fill(start);
        x.lanes = uint32_t(get(m.payload, c.rau_fet, "live_mask"));
        x.fair_ptr = x.fair_cnt = 0;
        x.credits = int(ccv::prov::kDecqWarpMax);   // a new slot's queue holds nothing of it
        x.held = false;
      }
    }
    if (has(c.ooe_fet, 0)) {
      // A redirect. Fetch ORDER is still the oracle's, so what FET can do is
      // check the redirect says where ccv-sim went, and take the new epoch
      // (a real FET discards in-flight fetches from older epochs).
      Receiver::Msg m = take(c.ooe_fet, 0);
      const unsigned rw = unsigned(get(m.payload, c.ooe_fet, "warp_id"));
      const unsigned fe = unsigned(get(m.payload, c.ooe_fet, "fetch_epoch"));
      // An epoch notice (A-74): OOE advanced the warp's epoch for a demotion
      // or kill. FET takes the epoch and nothing else -- no restore, no PC
      // change -- and fetches no more for the warp: either way it leaves its
      // slot (TI-24).
      if (get(m.payload, c.ooe_fet, "epoch_only") && get(m.payload, c.ooe_fet, "rewind")) {
        // A rewind beat (TI-24 (3)): the lanes in taken_mask resume at
        // target_pc. A lane in no beat keeps FET's PC.
        Warp &x = warps_[rw];
        const uint32_t lanes = uint32_t(get(m.payload, c.ooe_fet, "taken_mask"));
        uint64_t pc = get(m.payload, c.ooe_fet, "target_pc");
        uint64_t btid = uidClass(m.tid) == IdClass::kInstr ? m.tid : 0;
        // A held warp's beat (TI-40, AR's rev 164): its lanes step back
        // over the converged wait, which retired, so the restored warp
        // fetches the wait again and asks SYU again. Its record is the
        // C_BAR_WAIT at that PC, the last one fetched.
        // fet-ignore-held: the step-back skipped, the restored warp past its wait.
        if (get(m.payload, c.ooe_fet, "rewind_held")) {
          // What the beat asks, kept for checkParked: these lanes resume at
          // the wait, whatever FET then does with them.
          k_.hit("rewind_held");
          k_.parked[x.orc].held_lanes |= lanes;
          k_.parked[x.orc].held_pc = pc - (get(m.payload, c.ooe_fet, "held_long") ? 4 : 2);
        }
        if (get(m.payload, c.ooe_fet, "rewind_held") && k_.brk != "fet-ignore-held") {
          pc -= get(m.payload, c.ooe_fet, "held_long") ? 4 : 2;
          const auto &recs = recsOf(x);
          for (size_t i = std::min(x.next, recs.size()); i-- != 0;)
            if (recs[i].op == "C_BAR_WAIT" && recs[i].pc == pc) {
              btid = instrUid(warpSeq(x.orc, recs[i].seq));
              break;
            }
          // The wait runs again, so it is not counted retired until it
          // retires again (trace-only bookkeeping, for the checks).
          for (size_t i = k_.retire_order.size(); btid && i-- != 0;)
            if (seqWarp(uint32_t(k_.retire_order[i])) == x.orc) {
              if (k_.retire_order[i] == uidSeq(btid)) {
                k_.retire_order.erase(k_.retire_order.begin() + long(i));
                --k_.retired;
                k_.parked[x.orc].held_wait = true;
              }
              break;
            }
        }
        for (unsigned l = 0; l != kLanes; ++l)
          if (lanes >> l & 1u) x.lane_pc[l] = pc;
        x.rewound |= lanes;
        // held-no-clear: a rewind beat leaves held-ahead set (TI-46 (b)).
        if (k_.brk != "held-no-clear") x.held = false;
        // The oldest beat's uop, on the trace sideband: where this stub's
        // oracle-ordered fetch resumes after a restore (trace-only).
        if (btid && (!x.boundary_tid || seqIndex(uidSeq(btid)) < seqIndex(uidSeq(x.boundary_tid))))
          x.boundary_tid = btid;
      } else if (get(m.payload, c.ooe_fet, "epoch_only")) {
        epoch_[rw & 31] = fe;
        warps_[rw].stopped = true;
        // A killed warp's notice: its slot and checkpoints reset now (OA 436).
        if (kill_wait_ >> (rw & 31) & 1u) {
          kill_wait_ &= ~(1u << (rw & 31));
          warps_[rw].tier1 = kNoSlot;
          warps_[rw].live = 0;
          k_.hit("fet_kill_reset");
        }
      } else {
        Warp &x = warps_[rw];
        const uint64_t tgt = get(m.payload, c.ooe_fet, "target_pc");
        const uint32_t tmask = uint32_t(get(m.payload, c.ooe_fet, "taken_mask"));
        const unsigned ck = unsigned(get(m.payload, c.ooe_fet, "checkpoint_id"));
        if (const Record *r = rec(m.tid, "fet")) {
          if (tgt != r->target || tmask != r->taken)
            k_.fail("fet: seq %llu redirect to %llx for lanes %08x; ccv-sim %llx for %08x",
                    (unsigned long long)r->seq, (unsigned long long)tgt, tmask,
                    (unsigned long long)r->target, r->taken);
          // The checkpoint is FET's own: the one it took for this branch, back
          // through DEC and OOE. FET rebuilds the groups from it and tmask.
          auto k = x.ckpt_of.find(r->seq);
          if (k == x.ckpt_of.end() || k->second != ck)
            k_.fail("fet: seq %llu redirect names checkpoint %u, not the one FET took",
                    (unsigned long long)r->seq, ck);
        }
        // Restoring a checkpoint frees it and every younger one: the branches
        // that took them were on the wrong path (A-56). Applied before any free
        // landing this cycle -- the pair is latency-matched (A-58).
        for (auto it = x.taken_order.begin(); it != x.taken_order.end(); ++it)
          if (*it == ck) {
            // The restored branch resolved here (AR-24's fetch-to-resolve);
            // the younger ones never will.
            k_.hit("br_resolved");
            k_.hit("br_resolve_cycles", now_ - x.ckpt_at[ck]);
            for (auto j = it; j != x.taken_order.end(); ++j) x.live &= ~(1u << *j);
            x.taken_order.erase(it, x.taken_order.end());
            break;
          }
        x.await_redirect = x.wp_on = false;
        // A redirect squashes the held wait only if its branch is older.
        if (k_.brk != "held-no-clear" && x.held && seqIndex(uidSeq(m.tid)) < x.held_seq) x.held = false;
        // The split (IS-17 (b)): the branch's lanes OOE names as taken go to
        // the target, the rest of its group falls through. split-swap
        // sends each half the other's way.
        const bool swap = k_.brk == "split-swap";
        const uint32_t to_tgt = swap ? x.br_mask & ~tmask : tmask;
        // stay (AR-24 (b)): a ret's other lanes stay at the ret, to re-issue
        // with their own targets, rather than fall through. ccv-sim records a
        // ret a pass per distinct target (CP-54, snapshot 13b4cfd), so the
        // re-issue is the next record for them, and the picks check it.
        // ret-no-stay: they fall through instead.
        const bool stay = get(m.payload, c.ooe_fet, "stay") != 0 && k_.brk != "ret-no-stay";
        if (stay && (x.br_mask & ~to_tgt)) k_.hit("ret_pass");
        const unsigned before = groups(x);
        for (unsigned l = 0; l != kLanes; ++l)
          if (x.br_mask >> l & 1u)
            x.pc[l] = to_tgt >> l & 1u ? tgt : stay ? x.br_next - x.br_len : x.br_next;
        if ((tmask & x.br_mask) && (tmask & x.br_mask) != x.br_mask) k_.hit("split");
        if (groups(x) < before) k_.hit("reconverge");
        k_.peak("groups_peak", groups(x));
        x.br_mask = 0;
        epoch_[rw & 31] = fe;
        stale_next_ = k_.brk == "stale-epoch" && !stale_done_;
        stale_done_ = stale_done_ || stale_next_;
      }
    }
    // A demotion's migration (TI-24): the warp's PCs out to PCA, one a lane
    // within its window (IS-17). A lane OOE's beats rewound goes at the
    // boundary they named; any other at the next instruction the oracle's
    // order has for it from where fetch had reached, which is the boundary
    // only once OOE sends beats (TI-24 (3), the model's to send).
    if (has(c.rau_fet_mig, 0)) {
      const Bits m = take(c.rau_fet_mig, 0).payload;
      const unsigned w = unsigned(get(m, c.rau_fet_mig, "warp_id"));
      if (get(m, c.rau_fet_mig, "direction") != 0) {
        // A restore: the slot it lands in, before PCA's PCs arrive (A-65).
        Warp &x = warps_[w];
        take_slot(x, unsigned(get(m, c.rau_fet_mig, "tier1_id")));
        x.restoring = true;
        checkBounds(w, m, c.rau_fet_mig, "restore");
      } else {
        // A demotion's migration (AR 395): FET sends its PCs to PCA, and
        // decides the lanes no beat named, only once the warp's credits are
        // back to full as well -- sent less returned is zero, so OOE has
        // walked and dropped every uop FET sent it, stragglers held in DEC
        // included. --break mig-before-credits sends on the migration alone.
        mig_wait_.push_back(w);
      }
    }
    for (auto mw = mig_wait_.begin(); mw != mig_wait_.end();) {
      const unsigned w = *mw;
      if (warps_[w].credits < int(ccv::prov::kDecqWarpMax) && k_.brk != "mig-before-credits") {
        k_.hit("mig_credit_wait");   // OA 463: a cycle the wait held the migration
        ++mw;
        continue;
      }
      mw = mig_wait_.erase(mw);
      {
      Warp &x = warps_[w];
      const auto &recs = recsOf(x);
      // A timed or monitored wait's lanes leave SYU with the demotion (S7
      // op 2): unparked here, they re-run the wait after the restore.
      x.syu_parked &= ~x.timed_parked;
      x.timed_parked = 0;
      ccv::mig::State g;
      uint64_t upper = 0;
      for (unsigned l = 0; l != kLanes; ++l) {
        uint64_t pc = recs.empty() ? 0 : recs.back().pc;
        if (x.rewound >> l & 1u) {
          pc = x.lane_pc[l];
        } else {
          for (size_t i = x.next; i < recs.size(); ++i)
            if (recs[i].mask >> l & 1u) { pc = recs[i].pc; break; }
        }
        g.lane_pc[l] = (pc >> 1) & ((uint64_t(1) << ccv::kWLanePc) - 1);
        upper = pc >> ccv::kWPcWindow;
      }
      g.pc_upper = upper;
      // The live lanes after the beats (AR's response TI-27 (b)): every lane
      // a beat names is live again, which undoes an exit the squash took
      // back. Exact by then, so held to the boundary's mask.
      // beats-dead: FET keeps the lanes its fetched exits cleared.
      const uint32_t live = x.lanes | (k_.brk == "beats-dead" ? 0u : x.rewound);
      // The boundary by instruction: a cracked one's later uop (TI-36)
      // names its instruction, which a restore runs again whole.
      size_t bi = x.next;
      if (x.boundary_tid)
        for (size_t i = 0; i != recs.size(); ++i)
          if (warpSeq(x.orc, recs[i].seq) == uidSeq(x.boundary_tid)) { bi = i; break; }
      if (bi < x.lanes_at.size() && live != x.lanes_at[bi])
        k_.fail("fet: warp %u's live mask after the beats is %08x; at its boundary, %08x", w, live,
                x.lanes_at[bi]);
      g.live = live;
      // The fairness state (TI-27 (c)): FET cannot know the boundary's, so it
      // keeps its pointer, moved on to a live lane, and saturates the
      // counter, so lane r's group takes the first pick after the restore.
      unsigned ptr = x.fair_ptr;
      for (unsigned i = 0; live && !(live >> ptr & 1u) && i != kLanes; ++i) ptr = (ptr + 1) % kLanes;
      g.fair_ptr = ptr;
      g.fair_cnt = fair_n_;
      k_.parked[x.orc].rewound = x.rewound == ~0u;
      if (k_.parked[x.orc].rewound) k_.hit("rewound");
      // The trace identity of where it resumes rides with the PCs to PCA,
      // and back on a restore (trace-only).
      const uint64_t at = x.boundary_tid ? x.boundary_tid
                          : x.next < recs.size() ? instrUid(warpSeq(x.orc, recs[x.next].seq)) : 0;
      pca_q_.push_back({ccv::mig::pack(g), at, w, 0});
      }
    }
    // One beat a cycle, in order, a credit each (FA-8, WA rev 199).
    if (!pca_q_.empty() && can(c.fet_pca, 0)) {
      MigOut &o = pca_q_.front();
      send(c.fet_pca, 0, migBeatMsg(c.fet_pca, o.w, o.beat, o.packed), o.at);
      if (++o.beat == ccv::mig::kBeats) pca_q_.pop_front();
    }
    // A restored warp's PCs (IS-17): FET resumes it. This stub fetches in
    // the oracle's order, so it resumes at the record the trace identity
    // names, and holds each lane's PC to that record's.
    // Its beats first (FA-8): gathered in order, checked, never steering.
    Bits pca_packed;
    Receiver::Msg mm{};
    bool pca_whole = false;
    if (has(c.pca_fet, 0)) {
      mm = take(c.pca_fet, 0);
      std::string err;
      pca_whole = pca_in_.take(unsigned(get(mm.payload, c.pca_fet, "warp_id")),
                               unsigned(get(mm.payload, c.pca_fet, "mig_beat_idx")),
                               migBeatData(mm.payload, c.pca_fet), pca_packed, err);
      if (!err.empty()) k_.fail("fet: PCA's restore beats: %s", err.c_str());
    }
    if (pca_whole) {
      const ccv::mig::State st = ccv::mig::unpack(pca_packed);
      const unsigned w = unsigned(get(mm.payload, c.pca_fet, "warp_id"));
      Warp &x = warps_[w];
      x.orc = k_.orcIdx(w);   // its restore-allocate bound the context again
      const auto &recs = recsOf(x);
      // It resumes at the instruction the identity names, from its first
      // uop: a demotion between a cracked instruction's uops runs it again
      // whole, which both transfers allow (AR's response TI-36).
      // resume-mid: past an instruction whose first uop retired, losing the
      // rest of its uops.
      size_t at = recs.size();
      for (size_t i = 0; i != recs.size(); ++i)
        if (warpSeq(x.orc, recs[i].seq) == uidSeq(mm.tid)) { at = i; break; }
      if (k_.brk == "resume-mid" && uidSub(mm.tid) && at != recs.size()) ++at;
      if (uidSub(mm.tid)) k_.hit("crack_split");
      if (!x.restoring || at == recs.size()) {
        k_.fail("fet: PCs for warp %u, which is not being restored to a known place", w);
      } else {
        for (unsigned l = 0; l != kLanes; ++l) {
          const uint64_t pc = st.pc_upper << ccv::kWPcWindow | st.lane_pc[l] << 1;
          if ((recs[at].mask >> l & 1u) && pc != recs[at].pc)
            k_.fail("fet: restored warp %u lane %u at %llx, but it resumes at %llx", w, l,
                    (unsigned long long)pc, (unsigned long long)recs[at].pc);
          x.pc[l] = pc;
        }
        // The live lanes and the fairness state come back with the PCs.
        x.lanes = st.live;
        x.restored = true;
        x.fair_ptr = st.fair_ptr;
        x.fair_cnt = st.fair_cnt;
        x.br_mask = 0;
        // No reseed (OA 455 A, OA 462): every credit it held in flight at
        // demotion came home on its last slot before the migration (AR 395
        // (3)), so its count is already full. A
        // demotion's rewind beat has cleared held-ahead (held-no-clear: kept).
        if (k_.brk != "held-no-clear") x.held = false;
        x.next = at;
        x.launched = true;
        x.stopped = x.restoring = x.await_redirect = x.wp_on = false;
        x.live = 0;
        x.taken_order.clear();
        x.ckpt_of.clear();
        x.rewound = 0;
        x.boundary_tid = 0;
        k_.hit("resumed");
      }
    }
    // Decode-queue credits back from OOE, a tier-1 slot each (TI-46 (b)).
    for (unsigned s = 0; s != kChans[c.ooe_cred].rate; ++s)
      while (has(c.ooe_cred, s)) {
        const Bits m = take(c.ooe_cred, s).payload;
        const unsigned t = unsigned(get(m, c.ooe_cred, "tier1_id"));
        if (t != s) k_.fail("fet: a credit return names tier-1 slot %u on slot %u", t, s);
        Warp *x = nullptr;
        for (auto &wx : warps_) if (wx.second.tier1 == t) x = &wx.second;
        if (!x) continue;   // the slot's warp left; its credits go with it
        x->credits += int(get(m, c.ooe_cred, "credit_count"));
        if (x->credits > int(ccv::prov::kDecqWarpMax))
          k_.fail("fet: tier-1 slot %u's credits return to %d, over its share %u", t, x->credits,
                  ccv::prov::kDecqWarpMax);
        if (get(m, c.ooe_cred, "released")) x->held = false;
      }
    if (has(c.syu_fet, 0)) {
      // SYU's answer to a diverged wait (TI-40): its lanes run again. A
      // converged wait's answer goes to OOE, so one here for lanes not
      // parked is a mark gone wrong (no-wait-mark's symptom).
      const Bits m = take(c.syu_fet, 0).payload;
      const unsigned w = unsigned(get(m, c.syu_fet, "warp_id"));
      const uint32_t l = uint32_t(get(m, c.syu_fet, "lane_mask"));
      auto it = warps_.find(w);
      if (it == warps_.end() || (l & ~it->second.syu_parked) || !l) {
        k_.fail("fet: SYU releases warp %u lanes %08x, which are not waiting in FET", w, l);
      } else {
        it->second.syu_parked &= ~l;
        it->second.timed_parked &= ~l;
        k_.hit("bar_unpark");
      }
    }
    if (has(c.ooe_free, 0)) {
      // Checkpoints freed by correct resolutions. Every bit must name one
      // live here when it lands (V-46): a free that overtook its redirect, or
      // one for a squashed branch, would release another branch's.
      Receiver::Msg m = take(c.ooe_free, 0);
      const uint64_t fm = get(m.payload, c.ooe_free, "free_mask");
      for (unsigned b = 0; b != kChans[c.ooe_free].bits; ++b) {
        if (!(fm >> b & 1)) continue;
        const unsigned slot = b / kCkpts, ck = b % kCkpts;
        Warp *x = nullptr;
        for (auto &w : warps_)
          if (w.second.launched && w.second.tier1 == slot) x = &w.second;
        if (!x || !(x->live >> ck & 1)) {
          k_.fail("fet: a free for tier-1 slot %u checkpoint %u, which is not live", slot, ck);
          continue;
        }
        x->live &= ~(1u << ck);
        k_.hit("ckpt_free");
        k_.hit("br_resolved");
        k_.hit("br_resolve_cycles", now_ - x->ckpt_at[ck]);
        for (auto it = x->taken_order.begin(); it != x->taken_order.end(); ++it)
          if (*it == ck) { x->taken_order.erase(it); break; }
      }
    }
    if (has(c.miu_fet, 0)) {
      Receiver::Msg m = take(c.miu_fet, 0);
      // One miss outstanding, so the refill answers the one page waiting.
      if (itlb_wait_.empty()) { k_.fail("fet: an ITLB refill it did not ask for"); }
      else {
        // ppn [31:0], execute [32] (FA-31 (2)): FET asserts execute.
        const uint64_t e = get(m.payload, c.miu_fet, "itlb_refill");
        if (!(e >> 32 & 1)) k_.fail("fet: ITLB refill of page %llx without execute (FA-31 (2))",
                                    (unsigned long long)*itlb_wait_.begin());
        page_[*itlb_wait_.begin()] = e & 0xffffffffull;
        itlb_wait_.erase(itlb_wait_.begin());
      }
    }
    if (has(c.mlc_fet, 0)) {
      Receiver::Msg m = take(c.mlc_fet, 0);
      const unsigned id = unsigned(get(m.payload, c.mlc_fet, "req_id"));
      auto w = ifill_wait_.find(id);
      if (w == ifill_wait_.end()) {
        k_.fail("fet: a fill for req_id %u, which is not outstanding", id);
      } else {
        const uint64_t vl = w->second;
        line_[vl] = getLine(m.payload, field(c.mlc_fet, "line_data").lsb);
        ifill_wait_.erase(w);
        ids_.release(id);
      }
    }
    // Each warp fetches in its tier-1 slot's binding group, the slot RAU
    // placed it in (A-65): slots tier1 * bind_group upward, in order.
    const unsigned bg = kChans[c.fet_dec].bind_group;
    for (auto &wx : warps_) {
    const unsigned w = wx.first;
    Warp &x = wx.second;
    const auto &recs = recsOf(x);
    if (x.tier1 == kNoSlot) continue;   // exited or parked, its slot taken
    // AR-24's front-end cost: cycles a warp's fetch waits on a redirect.
    if (x.launched && !x.stopped && x.await_redirect) k_.hit("redirect_wait");
    for (unsigned s = x.tier1 * bg; s != x.tier1 * bg + bg && x.launched && !x.stopped &&
                                    (x.await_redirect || x.next == recs.size() ? x.wp_on
                                                                                : true); ++s) {
      if (x.await_redirect || x.next == recs.size()) {
        if (!fetchWrong(w, x, s)) break;
        continue;
      }
      // FET's own pick, checked against the record ccv-sim issued next.
      // After a restore the saturated counter may pick a group ccv-sim did
      // not (AR's response TI-27 (c)). Checking that order per lane needs
      // instructions ccv-sim never issued, which a trace-driven FET cannot
      // fetch; so a restored warp that departs follows ccv-sim's group,
      // counted, with its fairness state moved as that group's issue moves
      // it. Any other departure is a failure.
      // The waits ccv-sim tried and blocked before this record (TI-40): each
      // a pick, moving the fairness state as its issue would, whose blocked
      // lanes then sit at the wait. Applied once a record.
      if (x.tries_for != x.next) {
        x.tries_for = x.next;
        for (const Record::StallTry &t : recs[x.next].stalls_before) {
          const Pick tp = issued(x, t.pc, t.mask);
          x.fair_ptr = tp.ptr;
          x.fair_cnt = tp.cnt;
          x.bar_parked |= t.blocked;
          k_.hit("bar_park");
        }
      }
      // A parked group's passing wait: its barrier has completed in ccv-sim's
      // run, and the wait is the instruction. Lanes a diverged wait parked
      // fetch nothing until SYU answers it.
      // bar-park-off: no lane parked, so the pick finds a waiting group.
      if (recs[x.next].op == "C_BAR_WAIT") x.bar_parked &= ~recs[x.next].mask;
      if (k_.brk == "bar-park-off") x.bar_parked = 0;
      if (recs[x.next].mask & x.syu_parked) { k_.hit("bar_syu_wait"); break; }
      // The credit gate (TI-46 (b)): the next instruction's slots, exactly
      // as DEC cracks it. An oversize one borrows, only from full credits; a
      // held warp fetches at most r slots past its wait and never borrows.
      // held-over-r: a held warp fetches on past r.
      // borrow-partial: an oversize instruction borrows from any credits.
      {
        const int n = int(slots(recs[x.next]));
        const int share = int(ccv::prov::kDecqWarpMax);
        const bool full = x.credits >= share || (k_.brk == "borrow-partial" && x.credits > 0);
        const bool ok = x.held ? (k_.brk == "held-over-r" || x.ahead + unsigned(n) <= ccv::prov::kHeldAhead) &&
                                     n <= x.credits
                               : n <= share ? n <= x.credits : full;
        if (!ok) { k_.hit(x.held ? "held_ahead_wait" : "credit_wait"); break; }
      }
      Pick pk = pick(x);
      if (!pk.mask) break;   // no live lane: the warp has exited
      const Record &r = recs[x.next];
      const bool departs = pk.pc != r.pc || pk.mask != r.mask;
      if (departs && x.restored) pk = issued(x, r.pc, r.mask);
      bool ready = true;
      for (uint64_t a = pk.pc / kLine * kLine; a < pk.pc + r.size; a += kLine)
        if (!line_.count(a)) { ready = false; want(a); }
      if (!ready || !can(c.fet_dec, s)) break;
      if (departs && x.restored)
        k_.hit("order_diff");
      else if (departs)
        k_.fail("fet: warp %u picks %llx for lanes %08x; ccv-sim issued %llx for %08x (seq %llu)", w,
                (unsigned long long)pk.pc, pk.mask, (unsigned long long)r.pc, r.mask,
                (unsigned long long)r.seq);
      if (r.kind != "advance" && r.kind != "branch" && r.kind != "branchpred" && r.kind != "exit" &&
          r.kind != "fault" && r.kind != "return")
        k_.fail("fet: warp %u seq %llu is a %s, which this FET does not follow", w,
                (unsigned long long)r.seq, r.kind.c_str());
      uint64_t word = 0;
      for (unsigned b = 0; b != r.size; ++b) {
        const uint64_t a = r.pc + b;
        word |= uint64_t(line_[a / kLine * kLine][a % kLine]) << (8 * b);
      }
      if (k_.brk == "corrupt-fetch" && w == 0 && r.seq == 5) word ^= 0x100;
      Bits f = msgOf(c.fet_dec);
      put(f, c.fet_dec, "warp_id", w);
      put(f, c.fet_dec, "tier1_id", s / kChans[c.fet_dec].bind_group);
      put(f, c.fet_dec, "pc", r.pc);
      put(f, c.fet_dec, "instr", word);
      put(f, c.fet_dec, "length", r.size / 2 - 1);
      // The PC group's lanes and the warp's epoch ride with the instruction
      // (A-69, A-70). FET owns the groups; with no divergence model the
      // group is the lanes ccv-sim issued it to. corrupt-group-mask drops
      // lane 31 from one instruction's group; stale-epoch tags the first
      // instruction after a redirect with the epoch before it.
      uint32_t gmask = r.mask;
      if (k_.brk == "corrupt-group-mask" && w == 0 && r.seq == 5) gmask &= 0x7fffffffu;
      put(f, c.fet_dec, "group_mask", gmask);
      // The final exit (TI-27): the exit whose fetch clears the warp's last
      // live lanes. early-mark marks the first exit that leaves some live.
      if (r.kind == "exit") {
        const bool last = !(x.lanes & ~r.mask);
        const bool early = k_.brk == "early-mark" && !last && !x.marked;
        x.marked = x.marked || early;
        put(f, c.fet_dec, "final_exit", last || early);
      }
      // A barrier wait (TI-40; FET spec rev 22): a wait whose group is every
      // live lane is converged, marked all_waiting, and not parked: OOE holds
      // rename behind it until SYU's answer, and FET fetches on. A diverged
      // wait parks its lanes in FET until SYU answers them on ccv_syu_fet_rel,
      // which this oracle-ordered FET does not model yet: it refuses one.
      // no-wait-mark: the converged wait goes unmarked.
      if (const OpInfo *op = opByName(r.op); op && op->cls == kBarWait) {
        const bool conv = r.mask == x.lanes;
        put(f, c.fet_dec, "all_waiting", conv && k_.brk != "no-wait-mark");
        // Held-ahead from the wait OOE will hold (TI-46 (b)).
        if (conv && k_.brk != "no-wait-mark") {
          x.held = true;
          x.ahead = 0;
          x.held_seq = r.seq;
        }
        if (!conv) x.syu_parked |= r.mask;
        k_.hit(conv ? "bar_wait" : "bar_diverged");
      }
      // A timed or monitored wait (nanowait, mwait; PF-63/64, OI-386): no
      // rename hold, and FET parks its lanes as a diverged wait's, converged
      // or not, until SYU answers them on ccv_syu_fet_rel (ops.json's notes;
      // FET F8, FI-16). timed-wait-no-park: its lanes run on unparked.
      if (const OpInfo *op = opByName(r.op);
          op && (op->cls == kTimedWait || op->cls == kMonWait)) {
        if (k_.brk != "timed-wait-no-park") {
          x.syu_parked |= r.mask;
          x.timed_parked |= r.mask;
        }
        k_.hit("fet_timed_park");
      }
      // The parked idle mark (FA-30, OA 711; FET F15 (21)): a parked wait
      // that leaves no live lane runnable carries all_waiting and final_exit
      // both, so OOE starts the demotion timer and holds nothing.
      // park-idle-unmarked: no mark; park-idle-hold: all_waiting alone, the
      // converged hold, which OOE answers on its own channel and FET never.
      if (const OpInfo *op = opByName(r.op);
          op && (op->cls == kBarWait || op->cls == kTimedWait || op->cls == kMonWait) &&
          (r.mask & x.syu_parked) && !x.runnable()) {
        if (k_.brk != "park-idle-unmarked") {
          put(f, c.fet_dec, "all_waiting", 1);
          put(f, c.fet_dec, "final_exit", k_.brk != "park-idle-hold");
        }
        k_.hit("fet_park_idle");
      }
      // A chwidth's mark is its convergence (O-81; FET spec): set when its
      // group is every live lane, the wait's test. OOE faults an unmarked one
      // (F-WIDTH), and DEC copies the mark to each chwidth.multi sibling.
      // no-chw-mark: a converged chwidth goes unmarked.
      if (const OpInfo *op = opByName(r.op); op && op->chw) {
        // chw-mark-always: a diverged chwidth marked converged too.
        const bool conv = r.mask == x.lanes || k_.brk == "chw-mark-always";
        put(f, c.fet_dec, "all_waiting", conv && k_.brk != "no-chw-mark");
        k_.hit(conv ? "chw_converged" : "chw_diverged");
      }
      const unsigned ep = epoch_[w & 31];
      put(f, c.fet_dec, "fetch_epoch", stale_next_ ? (ep + kEpochs - 1) % kEpochs : ep);
      stale_next_ = false;
      // A branch takes a checkpoint of the PC groups, and FET predicts it.
      // The prediction is static not-taken (uniform-only prediction is the
      // FET session's). With all CCV_P_BR_CKPTS live, fetch stalls until
      // ccv_ooe_fet_ckpt_free or a redirect frees one (A-56). After a branch
      // it will mispredict, FET fetches only its wrong path (fetchWrong),
      // which holds no branch, until the redirect: the redirect then frees
      // only the branch's own checkpoint, and no free is ever owed for a
      // squashed branch.
      bool mispredict = false, pred_taken = false;
      if (const OpInfo *op = opByName(r.op); op && op->cls == kBranch) {
        unsigned ck = 0;
        while (ck != kCkpts && (x.live >> ck & 1)) ++ck;
        if (ck == kCkpts) { k_.hit("ckpt_full"); break; }   // every checkpoint live
        x.live |= 1u << ck;
        x.ckpt_at[ck] = now_;
        k_.hit("branches");
        x.taken_order.push_back(ck);
        k_.peak("ckpt_peak", x.taken_order.size());
        x.ckpt_of[r.seq] = ck;
        put(f, c.fet_dec, "checkpoint_id", ck);
        // pred-taken-any (OI's rev 210): predict taken when any lane takes
        // it, so V-41 must find the partial outcome a mispredict and redirect
        // the lanes that took it. FET fetches the wrong path past it, as
        // past any mispredict, until that redirect.
        const bool any = k_.brk == "pred-taken-any";
        pred_taken = perfect_ && r.taken != 0 && (r.taken == r.mask || any);
        put(f, c.fet_dec, "pred_taken", pred_taken);
        const bool partial = pred_taken && r.taken != r.mask;
        if (partial) k_.hit("fet_pred_partial");
        mispredict = (r.taken != 0 && !pred_taken) || partial;
        if (pred_taken) k_.hit("fet_perfect_taken");
        if (perfect_ && mispredict) k_.hit("fet_perfect_split");
      }
      // OA-455: nothing for a warp from its epoch notice (demote or kill)
      // until its restore activates, so a uop sent before the notice is in
      // the old epoch and dropped, and a restore needs no epoch advance.
      if (warps_[w].stopped || warps_[w].restoring)
        k_.fail("fet: warp %u sent seq %llu between its epoch notice and its restore", w,
                (unsigned long long)r.seq);
      // wrong-path-retire: one correct-path instruction of a row a wrong
      // path may hold goes as class wrong, so it retires as one.
      const bool as_wrong = k_.brk == "wrong-path-retire" && !as_wrong_done_ && r.kind == "advance" &&
                            wrongPathRow(opByName(r.op));
      as_wrong_done_ = as_wrong_done_ || as_wrong;
      send(c.fet_dec, s, f, as_wrong ? makeUid(IdClass::kWrong, warpSeq(x.orc, r.seq)) : instrUid(warpSeq(x.orc, r.seq)));
      if (!k_.fetched) { k_.fetched = true; k_.first_fetch = now_; }
      if (r.kind == "return") k_.hit("ret");
      else if (r.op == "CALL") k_.hit("call");
      // The pick is made: record the fairness state it started from, take
      // the new one, and move the group's lanes on. After a mismatch the
      // record's lanes move, so one wrong pick is reported once.
      if (x.lanes_at.size() <= x.next) x.lanes_at.resize(x.next + 1);
      x.lanes_at[x.next] = x.lanes;
      x.fair_ptr = pk.ptr;
      x.fair_cnt = pk.cnt;
      if (pk.fair) k_.hit("fair_pick");
      const unsigned before = groups(x);
      if (r.kind == "exit") {
        x.lanes &= ~r.mask;
      } else if (mispredict) {
        x.br_mask = r.mask;      // split or moved at the redirect
        x.br_next = r.pc + r.size;
        x.br_len = r.size;
      } else if (pred_taken) {
        for (unsigned l = 0; l != kLanes; ++l)
          if (r.mask >> l & 1u) x.pc[l] = r.target;
        if (groups(x) < before) k_.hit("reconverge");
      } else {
        for (unsigned l = 0; l != kLanes; ++l)
          if (r.mask >> l & 1u) x.pc[l] = r.pc + r.size;
        if (groups(x) < before) k_.hit("reconverge");
      }
      x.credits -= int(slots(r));
      if (x.held) x.ahead += slots(r);
      if (x.credits < 0) k_.hit("credit_borrow");
      ++x.next;
      // wp-past-fault (FI-10, FET F15 (17)): past a warp's faulting last
      // record, FET fetches on by the encoding, as a FET that cannot see the
      // fault does, until the fault's kill; DEC converts each refused row.
      if (k_.brk == "wp-past-fault" && x.next == recs.size() && r.kind == "fault") {
        x.wp_on = true;
        x.wp_pc = r.pc + r.size;
        x.wp_mask = r.mask;
        x.wp_n = 0;
      }
      if (mispredict) {
        x.await_redirect = true;
        // The path FET predicted: the fall-through, or a partial taken
        // prediction's target. no-wrong-path: FET waits as it used to.
        x.wp_on = k_.brk != "no-wrong-path" && !wrongPathOff();
        x.wp_pc = pred_taken ? r.target : r.pc + r.size;
        x.wp_mask = r.mask;
        x.wp_n = 0;
        if (!x.wp_on) break;
      }
    }
    }
    if (!itlbs_.empty() && can(c.fet_miu, 0)) {
      send(c.fet_miu, 0, itlbs_.front().msg, itlbs_.front().tid);
      itlbs_.pop_front();
    }
    if (!fills_.empty() && can(c.fet_mlc, 0)) {
      send(c.fet_mlc, 0, fills_.front().msg, fills_.front().tid);
      fills_.pop_front();
    }
  }

  /// CCV_WRONG_PATH=0: FET fetches no wrong path, awaiting each redirect as
  /// it did before TI-860 (FA F15 (13)'s interim mode, for comparison runs).
  static bool wrongPathOff() {
    static const bool off = [] {
      const char *v = std::getenv("CCV_WRONG_PATH");
      return v && std::string(v) == "0";
    }();
    return off;
  }
  /// One wrong-path fetch into slot s (FI-7 (1), TI-860): the next word on
  /// the predicted path, from lines FET already holds (it asks for none), its
  /// length by the opcode table's encoding, and class wrong, so no record
  /// is looked up for it anywhere. The path ends at a row a wrong path may
  /// not hold (wrongPathRow: memory, control, barriers, collectives...), at
  /// a line FET does not hold, after CCV_P_DECQ_WARP_MAX instructions, or
  /// at a word no row claims, which goes once, for DEC's F-ILLEGAL. Each
  /// takes a decode-queue credit, as any fetch does. False: nothing sent.
  bool fetchWrong(unsigned w, Warp &x, unsigned s) {
    const Ch &c = ch();
    uint64_t word = 0;
    for (unsigned b = 0; b != 6; ++b) {
      const uint64_t a = x.wp_pc + b;
      auto ln = line_.find(a / kLine * kLine);
      if (ln == line_.end()) {
        if (b < 2) { x.wp_on = false; k_.hit("wrong_path_line_end"); return false; }
        break;
      }
      word |= uint64_t(ln->second[a % kLine]) << (8 * b);
    }
    const OpEnc *e = encOfWord(word);
    const unsigned bytes = e ? e->bytes : 2u;
    for (unsigned b = 2; b < bytes; ++b)
      if (!line_.count((x.wp_pc + b) / kLine * kLine)) { x.wp_on = false; k_.hit("wrong_path_line_end"); return false; }
    // wp-past-fault: FET fetches the wrong path freely, past a refused row
    // and past a fault, as FET F15 (17) has the model do (FI-10), so DEC's
    // conversion of refused rows is run.
    const bool refused = e && !wrongPathRow(&kOps[e->opcode - 1]);
    if (refused && k_.brk != "wp-past-fault" && k_.brk != "wp-unpadded") { x.wp_on = false; k_.hit("wrong_path_stop"); return false; }
    // The word's predecode slots, as F14 (2) charges any word (FET F15
    // (23), FI-18 (a)); one per word before.
    const unsigned n = slotsOfWord(word);
    if (x.wp_n + n > ccv::prov::kDecqWarpMax) { x.wp_on = false; return false; }
    if (x.held ? x.ahead + n > ccv::prov::kHeldAhead || x.credits < int(n) : x.credits < int(n)) {
      k_.hit("credit_wait");
      return false;
    }
    if (!can(c.fet_dec, s)) return false;
    Bits f = msgOf(c.fet_dec);
    put(f, c.fet_dec, "warp_id", w);
    put(f, c.fet_dec, "tier1_id", s / kChans[c.fet_dec].bind_group);
    put(f, c.fet_dec, "pc", x.wp_pc);
    put(f, c.fet_dec, "instr", word & ((1ull << (8 * bytes)) - 1));
    put(f, c.fet_dec, "length", bytes / 2 - 1);
    put(f, c.fet_dec, "group_mask", x.wp_mask);
    put(f, c.fet_dec, "fetch_epoch", epoch_[w & 31]);
    send(c.fet_dec, s, f, makeUid(IdClass::kWrong, uint32_t(warpSeq(x.orc, wrong_seq_++))));
    k_.hit(e ? "wrong_path_fetched" : "wrong_path_fetched_illegal");
    x.wp_pc += bytes;
    x.wp_n += n;
    x.credits -= int(n);
    if (x.held) x.ahead += n;
    if (!e) x.wp_on = false;
    return true;
  }
  uint64_t wrong_seq_ = 0;   ///< wrong-path instructions fetched, for their ids
  bool as_wrong_done_ = false;   ///< wrong-path-retire's one instruction sent

  /// Ask for a line: translate its page first, then fill it. Each once.
  void want(uint64_t vline) {
    const Ch &c = ch();
    const uint64_t vp = vline / kPage;
    for (auto &w : ifill_wait_) if (w.second == vline) return;
    auto p = page_.find(vp);
    if (p == page_.end()) {
      // At most ONE miss outstanding: the refill names no page, so a second
      // miss would be unmatchable. Asserted across the pair by the bank's
      // ccv_common_chk_outstanding. itlb-double breaks it on purpose, by also
      // asking for the next page.
      if (!itlb_wait_.empty()) return;
      if (k_.brk == "itlb-double") {
        Bits r2 = msgOf(c.fet_miu);
        put(r2, c.fet_miu, "virtual_page", vp + 1);
        itlbs_.push_back({0, r2, makeUid(IdClass::kTxn, g_unowned_txn++)});
        itlb_wait_.insert(vp + 1);
      }
      Bits r = msgOf(c.fet_miu);
      put(r, c.fet_miu, "virtual_page", vp);
      itlbs_.push_back({0, r, makeUid(IdClass::kTxn, g_unowned_txn++)});
      itlb_wait_.insert(vp);
      return;
    }
    if (!ids_.any()) return;                 // all fills in flight: wait
    Bits r = msgOf(c.fet_mlc);
    const unsigned id = ids_.take();
    put(r, c.fet_mlc, "req_id", id);
    const uint64_t pa = p->second * kPage + vline % kPage;
    put(r, c.fet_mlc, "phys_addr", pa);
    const uint64_t tid = makeUid(IdClass::kTxn, g_unowned_txn++);
    fills_.push_back({0, r, tid});
    ifill_wait_[id] = vline;
  }

  bool busy() const override {
    bool left = false;
    for (auto &w : warps_)
      left = left || (w.second.launched && !w.second.stopped &&
                      w.second.next != recsOf(w.second).size());
    return left || !itlb_wait_.empty() ||
           !ifill_wait_.empty() || !fills_.empty() || !itlbs_.empty() || !pca_q_.empty();
  }
};

// ---- RAU: launches the kernel's warps, and swaps them ------------------------------

/// RAU admits the grid's CTAs in order, each whole (WA-26 (4)): every warp
/// a free warp context and the CTA a free CTA slot, both reused as CTAs
/// exit, so a grid may hold more warps than contexts. It holds
/// CCV_TIER1_WARPS slots and gives a free one to the oldest ready warp: an
/// admitted one waiting to launch, ready from the start, before one parked
/// in PCA. A launch is the warp's
/// allocation, its CTA configured, then FET's launch, each a message a
/// channel a cycle; an exit frees its slot (ccv_ooe_rau_status exited,
/// TI-24 (2)).
///
/// Swaps (TI-24, aligned with OI's swap environment, sim/ooe/ooe_test.cpp):
/// OOE raises the triggers at the ROB head and reports them on
/// ccv_ooe_rau_status (Q18); RAU decides. CCV_RAU_DEMOTE=mlc demotes on a
/// report whose head load is outstanding past the threshold (the trigger),
/// under the occmo3 rule (the default, CCV_RAU_DEMOTE=occmo3; DA rev 139),
/// =fallback on any stall report, and =off demotes nothing. Migrations
/// overlap up to CCV_RAU_MIG_MAX, one restore at a time, and a restored warp is not demoted again until
/// it has retired CCV_RAU_P instructions (8, the environment's P). A
/// demotion: drained -> the three commands out -> PCA's ack -> free. A
/// restore: restore-allocate (OOE allocates and sends RCU its map) -> the
/// three commands in -> PCA's ack, once every row is written ->
/// restore-activate. CCV_RAU_RESTORE=0 keeps what it parks, which ends its
/// run parked.
class Rau : public Stub {
public:
  Rau(int inst, Kernel &k) : Stub(inst, k) {
    k.restores = restore_;
    for (unsigned s = 0; s != ccv::kTier1Warps; ++s) free_.insert(s);
    // The kernel's warps wait for their grid's acceptance (gridWork), and
    // every admission for the reset zero of the whole SPM (WA-17 (5), AR 469
    // (6)): 1,024 rows, so the first launch comes about 1,050 cycles in.
    zq_.push_back({0, ccv::kSpmBytes - 1});
  }
  const char *kind() const override { return "rau"; }

private:
  static const char *env(const char *n, const char *d) { return getenv(n) ? getenv(n) : d; }
  /// CCV_RAU_DEMOTE: occmo3 by default (AR 467, DA rev 139), the MLC
  /// trigger under the occmo3 rule; =mlc is the same trigger under
  /// CCV_RAU_RULE (occmo3 unless =evict); =fallback, =at:<cycle>; =off (or
  /// any other value) demotes nothing, the default before DA rev 139.
  const std::string policy_ = [] {
    const std::string d = env("CCV_RAU_DEMOTE", "occmo3");
    return d == "occmo3" ? std::string("mlc") : d;
  }();
  const bool restore_ = std::string(env("CCV_RAU_RESTORE", "1")) != "0";
  /// The residency guard P: cfg's progress_threshold (WA-20 (12), AR 479),
  /// reset to CCV_PROGRESS_THRESHOLD; CRU's stub sends the CCV_RAU_P knob in
  /// it, so a P experiment survives the first cfg. 0 turns the guard off.
  unsigned P_ = ccv::prov::kProgressThreshold;
  /// cfg's demotion_threshold (CCV_RAU_DEMOTION_THRESHOLD, 0 under
  /// CCV_RAU_FALLBACK=off, through CRU's stub): latched whole with the rest,
  /// as RAU does (WA-27 (2)). The stub has no time fallback yet; the model's
  /// reads it (RAU spec, Policy).
  uint64_t demotion_threshold_ = ccv::prov::kDemotionThreshold;
  bool launch_enable_ = false;   ///< cfg's launch_enable, 0 until the first cfg
  uint64_t asid_ = 0;            ///< cfg's asid, the core's current ASID (WA-18 (2))
  /// code_bounds (F7, FA-31 (2)): the first and last code page's VPN,
  /// VA[47:16] of the grid descriptor's beats 3 and 4.
  void putCodeBounds(Bits &f, unsigned ch) const {
    const FieldDesc &cb = field(ch, "code_bounds");
    const unsigned vw = cb.width / 2, sh = ccv::kAddrBits - vw;
    const uint64_t m = (uint64_t(1) << vw) - 1;
    f.set(cb.lsb, vw, (grid_[3] >> sh) & m);
    f.set(cb.lsb + vw, vw, (grid_[4] >> sh) & m);
  }
  /// kill_limit's reset (AR 469 (18)): CCV_RAU_KILL_LIMIT, or the knob
  /// CCV_RAU_KILL_LIMIT_OVR for a short watchdog run (TI-691 (6)).
  const uint64_t kill_limit_ = [] {
    const char *v = std::getenv("CCV_RAU_KILL_LIMIT_OVR");
    return v && *v ? std::strtoull(v, nullptr, 0) : uint64_t(ccv::prov::kRauKillLimit);
  }();
  /// Migrations overlap (AR 457, RAU spec rev 66; DA rev 139, the default
  /// since): up to CCV_RAU_MIG_MAX in flight, demotions and the restore
  /// counted alike (demoting, or restore-allocated and not yet activated),
  /// the CCV_RAU_MIG_MAX param by default (PI-19), the env var overriding it;
  /// past it a report is declined (bin
  /// rau_mig_cap). The stub still runs one restore at a time.
  /// CCV_RAU_CONCURRENT=0 is the environment's serial RAU: one demotion at
  /// a time, a report meanwhile declined. rau-mig-over-cap ignores the cap,
  /// and the in-flight check in work() refuses the run.
  const bool concurrent_ = std::string(env("CCV_RAU_CONCURRENT", "1")) != "0";
  const unsigned mig_max_ = [] {
    unsigned n = unsigned(std::strtoul(env("CCV_RAU_MIG_MAX", "0"), nullptr, 0));
    return n ? n : unsigned(ccv::kRauMigMax);
  }();
  size_t migsInFlight() const { return demoting_.size() + (restore_busy_ ? 1 : 0); }
  /// The occmo3 rule (OA 582, AR 466; DA rev 139): on the MLC trigger,
  /// demote while the unexited warps outnumber the tier-1 slots, or while
  /// the warp has CCV_P_RAU_MO_THRESH memops outstanding (memops_out,
  /// saturating). CCV_RAU_RULE=evict demotes on every trigger, as before,
  /// on its own (OI-309, TI-706): the MLC trigger is the default either way,
  /// and only an explicit CCV_RAU_DEMOTE=occmo3 still asks for the rule.
  const bool occmo3_ = (getenv("CCV_RAU_DEMOTE") && std::string(getenv("CCV_RAU_DEMOTE")) == "occmo3") ||
                      std::string(env("CCV_RAU_RULE", "occmo3")) != "evict";
  unsigned unexited() const {
    return unsigned(waiting_.size() + queued_.size() + slot_of_.size() + parked_.size());
  }
  /// RAU restores only warps MIU has reported ready (RAU spec rev 25).
  /// CCV_RAU_READY=0 also restores one that is not into a slot that would
  /// otherwise idle, provisionally (AR's rev 115; about 1% lost on OI's
  /// sweep, so a knob, and provswap keeps it covered).
  const bool provisional_on_ = std::string(env("CCV_RAU_READY", "1")) == "0";
  /// Evict (DA, 2026-10-22, TI-21): RAU demotes a warp its trigger names
  /// whether or not another warp waits for the slot. CCV_RAU_MODE=swap
  /// demotes only when one does: a ready parked warp or a launch.
  const bool swap_ = std::string(env("CCV_RAU_MODE", "evict")) == "swap";

  std::set<unsigned> free_;                  ///< tier-1 slots
  std::set<unsigned> demoted_slot_;          ///< freed by a demotion, not yet refilled
  std::map<unsigned, unsigned> slot_of_;     ///< resident or moving warp -> its slot
  std::deque<unsigned> waiting_;             ///< oracles not yet admitted, in order
  // Whole-CTA admission (WA-2; RAU spec, Admission; task 118): a CTA is
  // admitted in order, once every one of its warps has a free warp context
  // and the CTA a free CTA slot whose region is clean; its warps then queue
  // for tier-1 slots. A context is the warp id on every channel; orc_of_
  // names the oracle (ccv-sim's run) it holds, as the host's bindCtx does.
  std::set<unsigned> free_ctx_ = [] {
    std::set<unsigned> s;
    for (unsigned i = 0; i != ccv::kWarpContexts; ++i) s.insert(i);
    return s;
  }();
  std::set<unsigned> free_cta_ = [] {
    std::set<unsigned> s;
    for (unsigned i = 0; i != ccv::prov::kMaxCta; ++i) s.insert(i);
    return s;
  }();
  std::map<unsigned, unsigned> orc_of_;      ///< context -> its oracle
  std::map<unsigned, unsigned> cta_slot_of_; ///< context -> its CTA slot
  std::map<uint32_t, unsigned> cta_live_;    ///< admitted ctaid -> its CTA slot (admit-per-warp)
  std::deque<unsigned> queued_;              ///< admitted contexts not yet launched, in order
  unsigned orc(unsigned w) const {
    auto i = orc_of_.find(w);
    return i == orc_of_.end() ? w : i->second;
  }
  std::deque<unsigned> parked_;              ///< in PCA, oldest first
  std::set<unsigned> restored_;              ///< restored at least once
  std::map<unsigned, unsigned> retired_;     ///< last retired_since_restore reported
  std::set<unsigned> demoting_;              ///< demoted, not yet parked
  std::set<unsigned> ready_;                 ///< MIU's orphans home since the last demote (TI-21)
  /// Restored before its ready report (RAU spec rev 24): it may demote
  /// whenever a ready warp or a launch wants its slot, and its P count
  /// starts at the report, from the retirements counted then.
  std::set<unsigned> provisional_;
  std::map<unsigned, unsigned> p_base_;
  std::set<unsigned> exited_;                ///< exited while RAU demotes it, awaiting the refusal (TI-25)
  bool restore_busy_ = false;

  // ---- the host launch path (Q-50; WA-1, WA-7, WA-8, WA-27, AR 468, AR 479;
  // task 118) -----------------------------------------------------------------
  // CRU's cfg and grid beats, and SPM's zero dones, are taken the cycle they
  // land, under kill and reset alike: credit on receipt (WA rev 62, the
  // schema's contract on each of RAU's eight receiving ends), which the
  // receivers here hold as CreditAt::Landing, so one taken a cycle late or
  // dropped counts cor_late. The grid's nine beats are staged, checked
  // (causes 0 to 4 in order) and answered on ccv_rau_cru_grid_evt; an
  // accepted grid's warps join the launch order the stub already keeps
  // (k_.orcs; a model must not read it), and the grid is done once nothing
  // of it is left and every slot it held has drained. A CTA's SPM region is
  // zeroed whenever it frees, a kill's included, after the drain wait
  // (CCV_LAT_HOP + CCV_LAT_DRAIN_SLACK cycles, then the slot's bit of the
  // drain level, all ones until MIU sends one); the whole SPM at reset. A
  // region is dirty from its zero to its done, which must match the zero
  // FIFO's head (WA-27 (7)), and no CTA admits over a dirty one.
  //   rau-hold-grid   a grid beat taken a cycle after it lands
  bool armed_ = false;
  uint64_t c0_ = 0;                 ///< RAU's first cycle
  uint64_t t_open_ = ~uint64_t(0);  ///< the first launch's cycle (CCV_RAU_DEMOTE=at:)
  std::vector<uint64_t> gbeats_;    ///< the staging entry's beats so far
  std::vector<uint64_t> grid_;      ///< the accepted grid's descriptor
  bool grid_live_ = false, staged_killed_ = false, held_beat_ = false;
  int grid_kill_cause_ = -1;        ///< the kill that ends the live grid, once its acks are in
  unsigned grid_tag_ = 0;
  std::deque<Bits> evt_q_;
  struct Region { uint64_t base, limit; };
  std::deque<Region> zq_;           ///< zeros to send
  std::deque<Region> dirty_;        ///< the zero FIFO: sent, done not yet in
  std::deque<std::pair<unsigned, uint64_t>> drain_wait_;   ///< CTA slot, the cycle its bit is read
  uint64_t drain_level_ = ~uint64_t(0);   ///< MIU's drain level, the last value taken
  std::set<unsigned> cta_freed_;
  uint64_t kill_wait_ = 0;          ///< cycles the kill has waited for its acks
  int kill_cause_ = 1;              ///< grid_cause of the kill in progress: 1 fault, 0 host
  static uint64_t spmShare() { return ccv::kSpmBytes >> ccv::prov::kWCtaSlot; }
  /// A CTA slot's .shared region, its first and last bytes in SPM (TI's rev
  /// 230): an equal share of SPM a slot, until RAU sizes it from the grid's
  /// .shared. spm-shared-region: every slot given slot 0's.
  Region regionOf(unsigned cs) const {
    const uint64_t sb = k_.brk == "spm-shared-region" ? 0 : cs * spmShare();
    return {sb, sb + spmShare() - 1};
  }
  bool dirty(const Region &r) const {
    for (const auto *q : {&zq_, &dirty_})
      for (const Region &z : *q)
        if (!(r.limit < z.base || r.base > z.limit)) return true;
    return false;
  }
  void gridEvt(unsigned evt, unsigned tag, unsigned cause) {
    const Ch &c = ch();
    Bits m = msgOf(c.rau_cru_evt);
    put(m, c.rau_cru_evt, "grid_evt", evt);
    put(m, c.rau_cru_evt, "grid_tag", tag);
    put(m, c.rau_cru_evt, "grid_cause", cause);
    evt_q_.push_back(m);
  }
  /// The last beat: the causes in order (schema ccv_rau_cru_grid_evt), and a
  /// grid staged while a kill is in progress, or one the host's kill named,
  /// ends killed with that kill's cause, with no accepted (WA-27 (3)).
  void intake() {
    const Ch &c = ch();
    const uint64_t b0 = gbeats_[0];
    const unsigned tag = unsigned(b0 & 0xff), asid = unsigned(b0 >> 8 & 0xff),
                   T = unsigned(b0 >> 16 & 0x7ff), bars = unsigned(b0 >> 27 & 0x1f);
    const uint64_t gran = b0 >> 32 & 0x7ff;
    int cause = T == 0 || T > 1024                       ? 0
                : gran * 128 > ccv::kSpmBytes            ? 1
                : bars > 16                              ? 2
                : tag == 0xff || (grid_live_ && tag == grid_tag_) ? 3
                : asid != asid_                          ? 4
                                                         : -1;
    (void)c;
    if (staged_killed_ || kill_ != Kill::kNone || mce_kill_) {
      gridEvt(3, tag, unsigned(kill_ != Kill::kNone ? kill_cause_ : 0));
    } else if (cause >= 0) {
      static const char *const bins[] = {"launch_error_T", "launch_error_spm", "launch_error_bar",
                                         "launch_error_tag", "launch_error_asid"};
      k_.hit(bins[cause]);
      gridEvt(2, tag, unsigned(cause));
    } else {
      grid_ = gbeats_;
      grid_live_ = true;
      grid_tag_ = tag;
      gridEvt(0, tag, 0);
      // The descriptor is the host's word; the runs are ccv-sim's. Held to
      // agree, for the check only.
      if ((grid_[1] & 0xffffffffu) != k_.ctas)
        k_.fail("rau: grid %u has %llu CTAs, but the kernel's runs have %u", tag,
                (unsigned long long)(grid_[1] & 0xffffffffu), k_.ctas);
      if (!(grid_[1] & 0xffffffffu)) k_.hit("grid_zero_cta");
      for (unsigned w = 0; w != k_.orcs.size(); ++w) waiting_.push_back(w);
    }
    staged_killed_ = false;
    gbeats_.clear();
  }
  /// A CTA's slot frees (its last exit, or the kill): the drain wait, then
  /// its zero; at once under the machine check, which waits on no drain.
  void ctaFree(unsigned cs, bool now) {
    if (cta_freed_.count(cs)) return;
    for (const auto &d : drain_wait_)
      if (d.first == cs) return;
    if (now) k_.hit("mc_skips_drain");
    drain_wait_.push_back({cs, now ? now_ : now_ + ccv::kLatHop + ccv::kLatDrainSlack});
  }
  void gridWork() {
    const Ch &c = ch();
    const uint64_t none = makeUid(IdClass::kNone, 0);
    if (has(c.cru_rau_grid, 0)) {
      if (k_.brk == "rau-hold-grid" && !held_beat_) {
        held_beat_ = true;   // the control: left a cycle, credited at landing
      } else {
        const Bits m = take(c.cru_rau_grid, 0).payload;
        const unsigned idx = unsigned(get(m, c.cru_rau_grid, "grid_beat_idx"));
        const bool last = get(m, c.cru_rau_grid, "grid_beat_last") != 0;
        if (!(mce_kill_ && k_.mce_done)) {   // dropped, credit and all, while dead
          if (idx != gbeats_.size())
            k_.fail("rau: grid beat %u where beat %zu was due", idx, gbeats_.size());
          gbeats_.push_back(get(m, c.cru_rau_grid, "grid_beat_data"));
          if (last) {
            if (gbeats_.size() != 9) k_.fail("rau: a grid of %zu beats, not 9", gbeats_.size());
            else intake();
            gbeats_.clear();
          }
        }
      }
    }
    if (has(c.miu_rau_drain, 0))
      drain_level_ = get(take(c.miu_rau_drain, 0).payload, c.miu_rau_drain, "drained_slots");
    if (has(c.spm_zero_done, 0)) {
      const uint64_t b = get(take(c.spm_zero_done, 0).payload, c.spm_zero_done, "spm_base");
      if (dirty_.empty() || dirty_.front().base != b) {
        // A refusal (WA-27 (7)): SPM answers in send order.
        if (dirty_.empty())
          k_.fail("rau: zero_done for SPM byte %llx, and the zero FIFO is empty", (unsigned long long)b);
        else
          k_.fail("rau: zero_done for SPM byte %llx, but the zero FIFO's head is byte %llx (WA-27 (7))",
                  (unsigned long long)b, (unsigned long long)dirty_.front().base);
        for (auto it = dirty_.begin(); it != dirty_.end(); ++it)
          if (it->base == b) { dirty_.erase(it); break; }
      } else {
        dirty_.pop_front();
      }
    }
    // The drain wait over: the slot's bit, then the region's zero.
    for (auto it = drain_wait_.begin(); it != drain_wait_.end();) {
      if (it->second <= now_ && (drain_level_ >> it->first & 1u)) {
        const Region r = regionOf(it->first);
        if (r.limit < ccv::kSpmBytes) zq_.push_back(r);
        cta_freed_.insert(it->first);
        // The slot is the next CTA's (WA-26 (4)): admit() takes it once its
        // region's zero is done.
        for (auto l = cta_live_.begin(); l != cta_live_.end(); ++l)
          if (l->second == it->first) { free_cta_.insert(l->second); cta_live_.erase(l); break; }
        it = drain_wait_.erase(it);
      } else {
        if (it->second <= now_) k_.hit("drain_wait");
        ++it;
      }
    }
    if (!zq_.empty() && can(c.rau_spm_zero, 0)) {
      Bits z = msgOf(c.rau_spm_zero);
      put(z, c.rau_spm_zero, "spm_base", zq_.front().base);
      put(z, c.rau_spm_zero, "spm_limit", zq_.front().limit);
      send(c.rau_spm_zero, 0, z, none);
      dirty_.push_back(zq_.front());
      zq_.pop_front();
      if (dirty_.size() >= 2) k_.hit("zero_queued_2");
    }
    // The grid's end: nothing of it left, and every slot it held drained.
    if (grid_live_ && kill_ == Kill::kNone && waiting_.empty() && queued_.empty() && slot_of_.empty() && parked_.empty() &&
        demoting_.empty() && launch_q_.empty() && drain_wait_.empty()) {
      if (grid_kill_cause_ >= 0) {
        gridEvt(3, grid_tag_, unsigned(grid_kill_cause_));
      } else {
        gridEvt(1, grid_tag_, 0);
        k_.hit("grid_done");
      }
      grid_live_ = false;
    }
    if (!evt_q_.empty() && can(c.rau_cru_evt, 0)) {
      send(c.rau_cru_evt, 0, evt_q_.front(), none);
      evt_q_.pop_front();
    }
  }

  /// Messages to OOE on ccv_rau_ooe_alloc, in order: a free lands before
  /// the slot's next allocation.
  struct AllocMsg { Bits m; int launch = -1; };   ///< launch: the warp it allocates
  std::deque<AllocMsg> alloc_q_;
  /// A launch's CTA configuration and FET's launch, after its allocation.
  struct Launch { unsigned w, slot; bool cta = false; };
  std::deque<Launch> launch_q_;
  /// A migration's three commands, to RCU, FET and PCA (A-45; TI-24 (1)),
  /// in that order, either way.
  struct Mig { unsigned w, slot, place, dir, sent; };
  std::deque<Mig> mig_q_;
  /// PCA's CCV_PCA_PLACES places, one more than CCV_PARKED_WARPS (AR 431).
  /// CCV_RAU_PLACES=n overrides the count for a test (AR 432): RAU then uses
  /// only the first n, so a few-warp kernel reaches full occupancy (RA-164's
  /// control); PCA keeps its own size.
  std::set<unsigned> places_ = [] {
    std::set<unsigned> p;
    unsigned n = unsigned(std::strtoul(env("CCV_RAU_PLACES", "0"), nullptr, 0));
    if (n == 0 || n > ccv::kPcaPlaces) n = ccv::kPcaPlaces;
    for (unsigned i = 0; i != n; ++i) p.insert(i);
    return p;
  }();
  /// Places promised to demotions in flight that have not drained yet
  /// (RA-164): each takes its place at drained, so demote() reserves it.
  size_t reserved() const {
    size_t r = 0;
    for (unsigned w : demoting_)
      if (!place_of_.count(w)) ++r;
    return r;
  }
  std::map<unsigned, unsigned> place_of_;    ///< parked or moving warp -> its place

  /// RAU's warp-to-CTA table: a CTA slot per CTA, whose warps all name it
  /// (CP-30). cta-per-warp gives each warp its own; cta-shared gives every
  /// warp slot 0.
  unsigned ctaSlot(unsigned w) const {
    if (k_.brk == "cta-per-warp") return w;
    if (k_.brk == "cta-shared") return 0;
    auto i = cta_slot_of_.find(w);
    return i != cta_slot_of_.end() ? i->second : k_.cta_of[orc(w)];
  }
  std::set<unsigned> cta_sent_;              ///< CTA slots whose rau_miu_cta is out
  /// A CTA slot's run of barrier entries is the most a CTA may have; the CTA
  /// takes the accepted descriptor's barrier_count of it (WA-25 (8)).
  static constexpr unsigned kBarriers = 1u << ccv::kWBarId;
  /// bar-count-zero, the control: every CTA given none, so OOE faults its
  /// first barrier, which ccv-sim ran.
  unsigned barCount() const {
    if (k_.brk == "bar-count-zero") return 0;
    return grid_.empty() ? kBarriers : unsigned(grid_[0] >> 27 & 0x1f);
  }
  /// SYU's allocate, demote, restore and free (TI-40), in order.
  std::deque<Bits> syu_q_;
  std::set<unsigned> syu_ready_;             ///< SYU's answer since the last demote (TI-40)
  std::map<unsigned, unsigned> cta_left_;    ///< warps of each CTA slot not yet exited
  std::map<unsigned, std::pair<uint32_t, unsigned>> cta_ctx_;   ///< a CTA slot's warp mask and last warp, from its allocate
  void syuOp(unsigned op, unsigned w) {
    const Ch &c = ch();
    Bits m = msgOf(c.rau_syu);
    put(m, c.rau_syu, "syu_alloc_op", op);
    put(m, c.rau_syu, "cta_slot", ctaSlot(w));
    put(m, c.rau_syu, "warp_id", w);
    if (op == kSyuAlloc || op == kSyuFree) {
      // The CTA whole (AR's rev 161): its warp contexts, its entries, and
      // its last warp's live lanes less one; every other warp has 32.
      // A context reused (WA-26 (4)) names its CTA slot afresh, so the
      // CTA's contexts are the admitted ones that name it now, kept from its
      // allocate for its free: by then an exited warp's context may be
      // another CTA's.
      uint32_t mask = 0;
      unsigned last = w;
      auto kept = cta_ctx_.find(ctaSlot(w));
      if (op == kSyuFree && kept != cta_ctx_.end()) {
        mask = kept->second.first;
        last = kept->second.second;
        cta_ctx_.erase(kept);
      } else {
        for (const auto &b : orc_of_) {
          const unsigned v = b.first;
          if (k_.brk == "cta-per-warp" ? v != w : ctaSlot(v) != ctaSlot(w) || free_ctx_.count(v)) continue;
          mask |= 1u << (v & 31);
          if (k_.orcs[orc(v)].warp_in_cta >= k_.orcs[orc(last)].warp_in_cta) last = v;
        }
        if (op == kSyuAlloc) cta_ctx_[ctaSlot(w)] = {mask, last};
      }
      const Oracle &o = k_.orcs[orc(last)];
      const unsigned first = 32 * o.warp_in_cta;
      const unsigned n = !o.threads ? kLanes : o.threads <= first ? 1 : std::min(o.threads - first, kLanes);
      put(m, c.rau_syu, "warp_id", last);
      put(m, c.rau_syu, "warp_mask", mask);
      put(m, c.rau_syu, "last_lanes", n - 1);
      put(m, c.rau_syu, "barrier_base", ctaSlot(w) * kBarriers % (1u << ccv::kWBarEntry));
      put(m, c.rau_syu, "barrier_count", barCount());
      if (op == kSyuAlloc) cta_left_[ctaSlot(w)] = unsigned(__builtin_popcount(mask));
    }
    syu_q_.push_back(m);
  }
  /// Restorable: MIU's orphans home, and SYU's answer in (TI-21, TI-40).
  bool isReady(unsigned w) const { return ready_.count(w) && syu_ready_.count(w); }

  Bits allocMsg(unsigned w, unsigned slot, unsigned op) {
    const Ch &c = ch();
    Bits a = msgOf(c.rau_ooe);
    put(a, c.rau_ooe, "warp_id", w);
    put(a, c.rau_ooe, "alloc_op", op);
    put(a, c.rau_ooe, "tier1_id", slot);
    if (op == kAllocLaunch || op == 2) {
      // Identity from RAU's warp-to-CTA table: each warp warp 0 of its CTA.
      put(a, c.rau_ooe, "ctaid", k_.orcs[orc(w)].ctaid + (k_.brk == "corrupt-ctaid" ? 1u : 0u));
      put(a, c.rau_ooe, "warp_in_cta", k_.orcs[orc(w)].warp_in_cta);
      // The CTA's barriers, the launch's (AR's rev 159 (3)): the accepted
      // descriptor's barrier_count, which ccv-sim ran with as -barriers.
      put(a, c.rau_ooe, "barrier_count", barCount());
      // Its CTA's slot (TI-34): the one rau_miu_cta names. Recorded for the
      // checks on what OOE stamps with it.
      put(a, c.rau_ooe, "cta_slot", ctaSlot(w));
      k_.cta_slot_of[w] = ctaSlot(w);
    }
    return a;
  }

  /// A free slot's next occupant (WA-3, WA-5 (b)): CCV_RAU_SLOT_ORDER=launch
  /// (the default, which PF-55's figures were measured with) gives it to a
  /// waiting launch before a ready parked warp; =restore to the parked warp
  /// first; =age to whichever is older by admission sequence, which a parked
  /// warp keeps (its oracle index: the grid's order).
  /// Bins slot_launch_first, slot_restore_first, slot_age_restore.
  const std::string slot_order_ = env("CCV_RAU_SLOT_ORDER", "launch");
  /// The head CTA's admission: every warp a free context, a free CTA slot,
  /// its region clean of every dirty one (WA-8: at first, the reset zero of
  /// the whole SPM). Bins admit_wait_ctx, admit_wait_cta, admit_wait_dirty.
  /// admit-per-warp, the control: one warp at a time, whatever its CTA still
  /// needs, so a CTA wider than the contexts left holds them all at its
  /// barrier.
  void admit() {
    if (waiting_.empty() || !launch_enable_ || kill_ != Kill::kNone) return;
    const uint32_t ctaid = k_.orcs[waiting_.front()].ctaid;
    const bool per_warp = k_.brk == "admit-per-warp";
    size_t n = 0;
    while (n != waiting_.size() && k_.orcs[waiting_[n]].ctaid == ctaid) ++n;
    if (per_warp) n = 1;
    if (free_ctx_.size() < n) { k_.hit("admit_wait_ctx"); return; }
    auto live = cta_live_.find(ctaid);
    unsigned cs;
    if (per_warp && live != cta_live_.end()) {
      cs = live->second;
    } else {
      if (free_cta_.empty()) { k_.hit("admit_wait_cta"); return; }
      cs = *free_cta_.begin();
      if (dirty(regionOf(cs))) { k_.hit("admit_wait_dirty"); return; }
      free_cta_.erase(free_cta_.begin());
      cta_freed_.erase(cs);
      cta_sent_.erase(cs);
      cta_left_.erase(cs);
      cta_live_[ctaid] = cs;
      // The admission (EV_RAU_ADMIT; WA rev 62, N2; WA-26 (4)): grid tag,
      // ctaid, CTA slot, on the trace sideband, where the host keys each
      // context's allocation by it. admit-evt-wrong-slot names the next slot.
      emit(now_, 0, EV_RAU_ADMIT, UNIT_RAU, grid_tag_, ctaid,
           k_.brk == "admit-evt-wrong-slot" ? (cs + 1) % ccv::prov::kMaxCta : cs);
    }
    for (size_t i = 0; i != n; ++i) {
      const unsigned ctx = *free_ctx_.begin();
      free_ctx_.erase(free_ctx_.begin());
      orc_of_[ctx] = waiting_.front();
      cta_slot_of_[ctx] = cs;
      waiting_.pop_front();
      queued_.push_back(ctx);
    }
  }
  bool launchOne() {
    if (free_.empty() || queued_.empty() || !launch_enable_) return false;
    const unsigned slot = *free_.begin(), w = queued_.front();
    if (t_open_ == ~uint64_t(0)) t_open_ = now_;
    free_.erase(free_.begin());
    queued_.pop_front();
    slot_of_[w] = slot;
    demoted_slot_.erase(slot);
    alloc_q_.push_back({allocMsg(w, slot, kAllocLaunch), int(w)});
    launch_q_.push_back({w, slot});
    return true;
  }
  /// The parked warp a restore would take now, or parked_.end(): the oldest
  /// MIU has reported ready, its replayed loads hitting. With none, and no
  /// launch pending, the oldest parked warp, provisionally: the slot would
  /// idle, and its replay merges at DCU into the fill in flight, so the wait
  /// saves nothing.
  std::deque<unsigned>::iterator restoreCandidate(bool &prov) {
    prov = false;
    if (free_.empty() || restore_busy_ || !restore_ ||
        (concurrent_ && migsInFlight() >= mig_max_ && k_.brk != "rau-mig-over-cap"))
      return parked_.end();
    auto p = parked_.begin();
    while (p != parked_.end() && !isReady(*p)) ++p;
    if (p == parked_.end() && provisional_on_ && waiting_.empty() && queued_.empty() && !parked_.empty()) {
      p = parked_.begin();
      prov = true;
    }
    return p;
  }
  bool restoreOne() {
    bool prov;
    auto p = restoreCandidate(prov);
    if (p == parked_.end()) return false;
    const unsigned slot = *free_.begin(), w = *p;
    if (prov) {
      provisional_.insert(w);
      k_.hit("provisional");
    }
    p_base_[w] = retired_[w] = 0;   // OOE counts from the restore
    free_.erase(free_.begin());
    parked_.erase(p);
    // A demoted warp's slot refilled by a parked warp (AR 412 (2)).
    if (demoted_slot_.erase(slot)) k_.hit("slot_refill_parked");
    slot_of_[w] = slot;
    restore_busy_ = true;
    alloc_q_.push_back({allocMsg(w, slot, 2), -1});   // restore-allocate (A-64)
    mig_q_.push_back({w, slot, place_of_[w], 1, 0});
    return true;
  }
  void place() {
    // Both a launch and a restore want a slot: the order decides.
    bool prov;
    admit();
    const bool contest = !queued_.empty() && restoreCandidate(prov) != parked_.end();
    if (slot_order_ == "restore") {
      if (restoreOne() && contest) k_.hit("slot_restore_first");
      while (launchOne()) {}
    } else if (slot_order_ == "age") {
      for (;;) {
        auto p = restoreCandidate(prov);
        if (p != parked_.end() && (queued_.empty() || orc(*p) < orc(queued_.front()))) {
          if (!queued_.empty()) k_.hit("slot_age_restore");
          restoreOne();
        } else if (!launchOne()) {
          break;
        }
      }
    } else {
      if (contest && free_.size() == 1) k_.hit("slot_launch_first");
      while (launchOne()) {}
      restoreOne();
    }
  }

  void status() {
    const Ch &c = ch();
    if (!has(c.ooe_status, 0)) return;
    const Bits m = take(c.ooe_status, 0).payload;
    const unsigned w = unsigned(get(m, c.ooe_status, "warp_id"));
    retired_[w] = unsigned(get(m, c.ooe_status, "retired_since_restore"));
    // A fatal fault (IS-2): RAU kills the context, every valid warp context
    // of it, and launches nothing more for it.
    if (get(m, c.ooe_status, "fault_taken")) {
      startKill(w);
      return;
    }
    if (get(m, c.ooe_status, "exited")) {
      // An exit that raced its own demotion (TI-25): OOE refuses the
      // demote, and the slot is freed once the refusal is in, so the free
      // never overtakes the demote at OOE.
      if (demoting_.count(w)) {
        exited_.insert(w);
        return;
      }
      exit(w);
      return;
    }
    // OOE's barrier trigger (TI-40; OA 585 (1): with demote_fallback off, a
    // stalled report with no MLC miss is the held wait's): under =mlc it
    // demotes, exempt from occmo3 and P (WA's E9, WA-22), as RAU's model's
    // kind 1. barrier-no-demote ignores it, the stub's old rule, and a CTA
    // wider than the tier-1 slots then waits at its barrier for ever.
    const bool barrier = policy_ == "mlc" && get(m, c.ooe_status, "stalled") != 0 &&
                         !get(m, c.ooe_status, "mlc_miss_seen") && k_.brk != "barrier-no-demote";
    if (barrier) {
      k_.hit("barrier_trigger");
      demote(w, true);
      return;
    }
    bool want = policy_ == "fallback" ? get(m, c.ooe_status, "stalled") != 0
                : policy_ == "mlc"    ? get(m, c.ooe_status, "mlc_miss_seen") != 0
                                      : false;
    if (want && policy_ == "mlc" && occmo3_) {
      const unsigned mo = unsigned(get(m, c.ooe_status, "memops_out"));
      const bool occ = unexited() > ccv::kTier1Warps, cnt = mo >= ccv::prov::kRauMoThresh;
      if (cnt && !occ) k_.hit("occmo3_by_count");
      if (occ) k_.hit("occmo3_by_occupancy");
      if (!occ && !cnt) k_.hit("occmo3_declined");
      want = occ || cnt;
    }
    if (want) demote(w);
  }
  /// The exit's quiesce: free the slot, and with it the CTA's (one warp a
  /// CTA, so every exit is its CTA's last).
  void exit(unsigned w) {
    auto s = slot_of_.find(w);
    if (s == slot_of_.end()) { k_.fail("rau: warp %u exits, and holds no slot", w); return; }
    k_.snapshotFinal(w);
    alloc_q_.push_back({allocMsg(w, s->second, kAllocFree), -1});
    free_.insert(s->second);
    slot_of_.erase(s);
    // The CTA's last warp: its barrier entries go (TI-40), and its slot
    // frees: the drain wait, then its SPM region's zero (task 118).
    if (cta_left_.count(ctaSlot(w)) && --cta_left_[ctaSlot(w)] == 0) {
      syuOp(kSyuFree, w);
      ctaFree(ctaSlot(w), false);
    }
    k_.hit("slot_reuse", waiting_.empty() && queued_.empty() && parked_.empty() ? 0 : 1);
    // The context is free for the next CTA's warps (WA-26 (4)), its state
    // with it; the host's binding goes with the free above.
    restored_.erase(w);
    retired_.erase(w);
    p_base_.erase(w);
    ready_.erase(w);
    syu_ready_.erase(w);
    free_ctx_.insert(w);
  }

  /// The kill (V-24; RAU spec, Kill): the mask of every valid warp context,
  /// resident, moving or parked, broadcast with an epoch, kill_valid a cycle
  /// ahead of the mask; then the eight owners' acks, each counted only at
  /// this epoch (a late ack from an earlier kill cannot satisfy this one);
  /// then RAU's tables let the killed warps go. no-kill: RAU never kills.
  enum class Kill { kNone, kValid, kWait } kill_ = Kill::kNone;
  uint32_t kill_mask_ = 0, kill_acked_ = 0;
  unsigned kill_epoch_ = 0;
  /// CRU's kill of every grid (AR 370's machine check, ccv_cru_rau_cfg
  /// kill_req): no warp faulted, every valid context goes, and nothing
  /// launches after it (the core is dead until the host resets it). One
  /// that arrives during a fault's kill starts when that one completes.
  bool mce_kill_ = false, mce_pending_ = false, host_pending_ = false;
  /// cfg is latched whole (WA-27 (2)): the thresholds, launch_enable and
  /// asid, and kill_req with kill_grid. All ones is CRU's machine check;
  /// the live grid's tag is the host's kill of it (cause 0), and a tag that
  /// names no grid kills nothing (WA-27). A staged grid the kill names ends
  /// killed at its last beat.
  void cfg() {
    const Ch &c = ch();
    if (has(c.cru_rau_cfg, 0)) {
      const Bits m = take(c.cru_rau_cfg, 0).payload;
      demotion_threshold_ = get(m, c.cru_rau_cfg, "demotion_threshold");
      P_ = unsigned(get(m, c.cru_rau_cfg, "progress_threshold"));
      launch_enable_ = get(m, c.cru_rau_cfg, "launch_enable") != 0;
      asid_ = get(m, c.cru_rau_cfg, "asid");
      if (get(m, c.cru_rau_cfg, "kill_req")) {
        const uint64_t g = get(m, c.cru_rau_cfg, "kill_grid");
        const uint64_t all = (uint64_t(1) << field(c.cru_rau_cfg, "kill_grid").width) - 1;
        if (g == all) {
          mce_pending_ = true;
        } else {
          if (!gbeats_.empty() && (gbeats_[0] & 0xff) == g) staged_killed_ = true;
          if (grid_live_ && g == grid_tag_) host_pending_ = true;
          else if (!staged_killed_) k_.hit("kill_host_stale");
        }
      }
    }
    if (mce_pending_ && kill_ == Kill::kNone) {
      mce_pending_ = false;
      mce_kill_ = true;
      // grid_cause 2 for every machine-check kill, CRU's own included (WA re
      // WI on TI-712): the cause follows the kill's kind alone. Control
      // mce-cause-0 sends the host's 0, which CRU's check refuses.
      kill_cause_ = k_.brk == "mce-cause-0" ? 0 : 2;
      startKill(~0u);
    } else if (host_pending_ && kill_ == Kill::kNone) {
      host_pending_ = false;
      kill_cause_ = 0;
      startKill(~0u);
    }
  }
  void startKill(unsigned faulted) {
    if (kill_ != Kill::kNone || k_.brk == "no-kill") return;
    if (faulted != ~0u) kill_cause_ = 1;
    kill_wait_ = 0;
    if (faulted != ~0u) k_.snapshotFinal(faulted);   // its state at the fault, before OOE releases it
    uint32_t mask = 0;
    for (const auto &s : slot_of_) mask |= 1u << (s.first & 31);
    for (unsigned w : parked_) mask |= 1u << (w & 31);
    for (unsigned w : demoting_) mask |= 1u << (w & 31);
    for (const auto &p : place_of_) mask |= 1u << (p.first & 31);
    kill_mask_ = mask;
    kill_epoch_ = (kill_epoch_ + 1) % (1u << ccv::prov::kWKillEpoch);
    kill_acked_ = 0;
    kill_ = Kill::kValid;
    // Nothing more launches for the context: a warp still waiting is gone.
    for (unsigned w : waiting_) k_.killed.insert(w);
    waiting_.clear();
    // Admitted, never launched: the oracle is killed, the context free, and
    // a CTA slot none of whose warps went out is the next grid's at once.
    for (unsigned w : queued_) {
      k_.killed.insert(orc(w));
      free_ctx_.insert(w);
    }
    queued_.clear();
    for (auto l = cta_live_.begin(); l != cta_live_.end();)
      if (!cta_sent_.count(l->second)) { free_cta_.insert(l->second); l = cta_live_.erase(l); }
      else ++l;
    k_.hit("kill");
  }
  uint64_t kill_lane_at_ = ~uint64_t(0);   ///< the cycle kill_valid lands
  /// The mask and epoch on the wire (PI-34): held from kill_valid + 1 to the
  /// next kill_valid, as the RAU spec (Kill) and PI-7 (3) have it and WI's
  /// model does, never back to 0 when the kill ends: PCA's and RCU's RTL
  /// read an epoch change with no kill_valid as a kill that met a gated edge.
  uint32_t kill_mask_out_ = 0;
  unsigned kill_epoch_out_ = 0;
  void killStep() {
    fabOut("kill_warp_mask", kill_mask_out_);
    fabOut("kill_epoch", kill_epoch_out_);
    // RI-57 (TI 452): a lane op is in flight as the kill lands (the cycle
    // after kill_valid goes out), its result not yet sent to RCU, so RCU takes
    // it under the kill. Read then from the slot of the cycle kill_valid went
    // out, which every lane finished in both hosts (step-order independent).
    if (now_ == kill_lane_at_) {
      if (k_.lane_inflight_at[unsigned((now_ - 1) & 1)]) k_.hit("kill_lane");
      kill_lane_at_ = ~uint64_t(0);
    }
    if (kill_ == Kill::kValid) {
      fabOut("kill_valid", 1);
      kill_mask_out_ = kill_mask_;   // on the wire from the next cycle
      kill_epoch_out_ = kill_epoch_;
      kill_lane_at_ = now_ + 1;
      kill_ = Kill::kWait;
      return;
    }
    if (kill_ != Kill::kWait) return;
    const FabDesc &acks = Stub::fab("kill_ack");
    for (unsigned i = 0; i != acks.nblks; ++i)
      if (fabIn("kill_ack", i) && fabIn("kill_ack_epoch", i) == kill_epoch_) kill_acked_ |= 1u << i;
    // A machine-check kill waits for no ack from MIU (AR 387, AR 389; RAU
    // spec rev 63): a committed store whose merge read DCU withheld never
    // drains, and the core is dead until the host resets it. The model
    // still holds the other seven owners to theirs.
    uint32_t need = (1u << acks.nblks) - 1;
    if (mce_kill_)
      for (unsigned i = 0; i != acks.nblks; ++i)
        if (acks.blks[i] == Blk::MIU) need &= ~(1u << i);
    k_.kill_unacked = need & ~kill_acked_;
    // The watchdog (AR 469 (18)): a fault's or the host's kill, never the
    // machine check's, waits kill_limit cycles for its acks. RAU escalates
    // to a machine check (grid_cause 2); the stub does not, so a kill past
    // it fails the run, once.
    if (k_.kill_unacked && !mce_kill_ && ++kill_wait_ == kill_limit_) {
      k_.hit("kill_watchdog");
      k_.fail("rau: the kill's acks (missing %x) not in within kill_limit, %llu cycles", k_.kill_unacked,
              (unsigned long long)kill_limit_);
    }
    if (k_.kill_unacked) return;
    if (mce_kill_) k_.mce_done = true;
    // Every owner has quiesced: the killed warps hold nothing anywhere.
    for (unsigned w = 0; w != 32; ++w) {
      if (!(kill_mask_ >> w & 1u)) continue;
      k_.killed.insert(orc(w));
      free_ctx_.insert(w);
      restored_.erase(w);
      retired_.erase(w);
      p_base_.erase(w);
      auto s = slot_of_.find(w);
      if (s != slot_of_.end()) { free_.insert(s->second); slot_of_.erase(s); }
      auto p = place_of_.find(w);
      if (p != place_of_.end()) { places_.insert(p->second); place_of_.erase(p); }
      parked_.erase(std::remove(parked_.begin(), parked_.end(), w), parked_.end());
      demoting_.erase(w);
      ready_.erase(w);
      syu_ready_.erase(w);
      provisional_.erase(w);
      exited_.erase(w);
    }
    launch_q_.clear();
    mig_q_.clear();
    demote_q_.clear();
    restore_busy_ = false;
    kill_ = Kill::kNone;
    // Every CTA the kill ended frees its slot: the drain wait and its zero,
    // at once under the machine check; the live grid ends killed once they
    // have (gridWork).
    for (unsigned cs : cta_sent_)
      if (!cta_left_.count(cs) || cta_left_[cs]) ctaFree(cs, mce_kill_);
    if (grid_live_) grid_kill_cause_ = kill_cause_;
  }

  /// A ready parked warp or a launch waits for a slot: what lets a
  /// provisional warp demote, and any warp under swap.
  bool wanted() const {
    if (!waiting_.empty() || !queued_.empty()) return true;
    for (unsigned w : parked_)
      if (isReady(w)) return true;
    return false;
  }

  /// barrier: OOE's barrier trigger (a stalled report with no MLC miss,
  /// TI-40), exempt from the residency guard as RAU's model holds it (WA-22).
  void demote(unsigned w, bool barrier = false) {
    const Ch &c = ch();
    if (concurrent_ && migsInFlight() >= mig_max_ && !demoting_.count(w) && slot_of_.count(w) &&
        k_.brk != "rau-mig-over-cap") {
      k_.hit("rau_mig_cap");
      return;
    }
    // The residency guard (P, cfg's progress_threshold): bin decline_P.
    const bool p_want = restored_.count(w) && (!provisional_.count(w) || k_.brk == "guard-at-restore") &&
                        retired_[w] < p_base_[w] + P_;
    if (p_want && barrier && slot_of_.count(w) && !demoting_.count(w)) k_.hit("barrier_exempt_P");
    const bool p_guard = p_want && !barrier;
    if (p_guard && slot_of_.count(w) && !demoting_.count(w)) k_.hit("decline_P");
    if ((!concurrent_ && !demoting_.empty()) || demoting_.count(w) || !slot_of_.count(w) || k_.parkedNow(orc(w)) ||
        (k_.parked.count(orc(w)) && !k_.parked[orc(w)].restored) || p_guard ||
        (provisional_.count(w) && !wanted() && k_.brk != "demote-unwanted") ||
        (swap_ && !wanted()))
      return;
    // RA-164, AR 431 (1): a demotion takes a PCA place at drained, and only
    // a restore frees one, so a demotion with no place left over the ones
    // reserved could wait on the restore its own slot is to make room for
    // (gtw32 had 4 slots + 28 places, 32 warps). It stays resident instead,
    // until a place frees. The spare place (CCV_PCA_PLACES = 29) is what
    // lets one demote at full occupancy. demote-no-place: demote anyway;
    // drained then finds PCA full.
    if (places_.size() <= reserved() && k_.brk != "demote-no-place") {
      k_.hit("demote_no_place");
      return;
    }
    if (provisional_.erase(w)) k_.hit("prov_demote");
    demoting_.insert(w);
    ready_.erase(w);   // the demotion's own discard reports it again
    syu_ready_.erase(w);
    syuOp(kSyuDemote, w);   // SYU answers its waits to RAU from now (TI-40)
    // The parked record starts afresh, but keeps its PC: a restored warp's
    // resume_pc stays valid to its next drained, which may say pc_kept
    // (AR 407 (3)).
    const uint64_t kept_pc = k_.parked.count(orc(w)) ? k_.parked[orc(w)].resume_pc : 0;
    k_.parked[orc(w)] = Kernel::Parked();
    k_.parked[orc(w)].resume_pc = kept_pc;
    Bits d = msgOf(c.rau_demote);
    put(d, c.rau_demote, "warp_id", w);
    put(d, c.rau_demote, "squash_to_retirement", 1);
    demote_q_.push_back(d);
  }
  std::deque<Bits> demote_q_;

  /// OOE's drained report: a demotion's migration starts, or, refused, ends.
  void drained(const Bits &m) {
    const Ch &c = ch();
    const unsigned w = unsigned(get(m, c.ooe_drained, "warp_id"));
    if (!demoting_.count(w) || !slot_of_.count(w)) k_.fail("rau: warp %u drained, but RAU never demoted it", w);
    if (get(m, c.ooe_drained, "refused") && k_.brk != "ignore-refused") {
      // Refused (TI-25): the exit retired first. No migration; the exit
      // frees the slot, now if its report is in, else when it comes.
      demoting_.erase(w);
      k_.parked.erase(orc(w));
      syuOp(kSyuRestore, w);   // resident after all
      k_.hit("refused");
      if (exited_.erase(w)) exit(w);
      return;
    }
    if (exited_.count(w))
      k_.fail("rau: warp %u drained after its exit retired, where OOE refuses (TI-25)", w);
    // pc_kept (AR 406, AR 408): nothing of the warp retired since its slot
    // was allocated, so drained's resume_pc is don't-care and RAU resumes it
    // at the PC it allocated the slot with: the grid's start_pc after a
    // launch, the restored resume_pc after a restore (AR 407). The parked
    // check then holds that PC to ccv-sim's. rau-pc-from-drained: RAU takes
    // drained's resume_pc anyway.
    if (get(m, c.ooe_drained, "pc_kept") && k_.brk != "rau-pc-from-drained") {
      if (restored_.count(w)) {
        k_.hit("pc_kept_restore");   // the record's PC, left as it was
      } else {
        k_.parked[orc(w)].resume_pc = k_.orcs[orc(w)].code_base + k_.orcs[0].entry;
        k_.hit("pc_kept_launch");
      }
    } else {
      k_.parked[orc(w)].resume_pc = get(m, c.ooe_drained, "resume_pc");
    }
    if (places_.empty()) {
      k_.fail("rau: warp %u drained, and PCA has no free place", w);
    } else {
      const unsigned pl = *places_.begin();
      // pca-place: a place handed out and never taken off the free list,
      // so the next demotion gets it again and PCA must refuse it.
      if (k_.brk != "pca-place") places_.erase(places_.begin());
      // The last free place taken: at full occupancy, the spare (AR 431).
      if (places_.empty()) k_.hit("demote_spare");
      place_of_[w] = pl;
      mig_q_.push_back({w, slot_of_[w], pl, 0, 0});
    }
  }

  void migration() {
    const Ch &c = ch();
    const uint64_t none = makeUid(IdClass::kNone, 0);
    if (!demote_q_.empty() && can(c.rau_demote, 0)) {
      send(c.rau_demote, 0, demote_q_.front(), none);
      k_.hit("demote");
      demote_q_.pop_front();
    }
    if (has(c.miu_ready, 0)) {
      const unsigned w = unsigned(get(take(c.miu_ready, 0).payload, c.miu_ready, "warp_id"));
      ready_.insert(w);
      k_.hit("ready");
      // A provisional warp's report clears the mark and starts its P count.
      if (provisional_.erase(w)) p_base_[w] = retired_[w];
    }
    if (has(c.syu_rau, 0)) {
      syu_ready_.insert(unsigned(get(take(c.syu_rau, 0).payload, c.syu_rau, "warp_id")));
      k_.hit("syu_ready");
    }
    // PF-63/64 (TI-888, SI-6 (2)): a timed (CRU) or monitored (DCU) wake
    // sets a demoting or parked warp's SYU-ready, as SYU's answer does, so a
    // demoted waiter is restored once MIU's report is in too (the RAU
    // model's takeWake, RAU tab rev 182); a resident warp's wake is dropped.
    // twake-no-restore: the wake ignored, the stub's old rule.
    for (const bool timed : {true, false}) {
      if (!fabIn(timed ? "cru_twake_valid" : "dcu_mwake_valid")) continue;
      const unsigned w = unsigned(fabIn(timed ? "cru_twake_id" : "dcu_mwake_id"));
      const bool out = demoting_.count(w) || std::find(parked_.begin(), parked_.end(), w) != parked_.end();
      if (!out) {
        k_.hit("rau_wake_resident");
      } else if (k_.brk != "twake-no-restore") {
        syu_ready_.insert(w);
        k_.hit(timed ? "rau_twake_restore" : "rau_mwake_restore");
      }
    }
    if (!syu_q_.empty() && can(c.rau_syu, 0)) {
      send(c.rau_syu, 0, syu_q_.front(), none);
      syu_q_.pop_front();
    }
    if (has(c.ooe_drained, 0)) drained(take(c.ooe_drained, 0).payload);
    // The three commands, either way: to FET also the slot (vacated or
    // taken), to PCA the place.
    if (!mig_q_.empty()) {
      Mig &g = mig_q_.front();
      if (g.dir == 1 && g.sent == 0 && !alloc_q_.empty()) {
        // the restore-allocate goes first, so OOE's map is on its way
      } else if (g.sent == 0 && can(c.rau_rcu_mig, 0)) {
        Bits r = msgOf(c.rau_rcu_mig);
        put(r, c.rau_rcu_mig, "warp_id", g.w);
        put(r, c.rau_rcu_mig, "direction", g.dir);
        send(c.rau_rcu_mig, 0, r, none);
        ++g.sent;
      } else if (g.sent == 1 && can(c.rau_fet_mig, 0)) {
        Bits f = msgOf(c.rau_fet_mig);
        put(f, c.rau_fet_mig, "warp_id", g.w);
        put(f, c.rau_fet_mig, "tier1_id", g.slot);
        put(f, c.rau_fet_mig, "direction", g.dir);
        // A restore carries the warp's asid and code_bounds again (FA-31
        // (1)): the one grid's, and cfg's asid. mig-bad-bounds: the last
        // page one past the code's.
        if (g.dir == 1) {
          put(f, c.rau_fet_mig, "asid", asid_);
          putCodeBounds(f, c.rau_fet_mig);
          if (k_.brk == "mig-bad-bounds") {
            const FieldDesc &cb = field(c.rau_fet_mig, "code_bounds");
            const unsigned vw = cb.width / 2;
            f.set(cb.lsb + vw, vw, f.get(cb.lsb + vw, vw) + 1);
          }
        }
        send(c.rau_fet_mig, 0, f, none);
        ++g.sent;
      } else if (g.sent == 2 && can(c.rau_pca_mig, 0)) {
        Bits q = msgOf(c.rau_pca_mig);
        put(q, c.rau_pca_mig, "warp_id", g.w);
        put(q, c.rau_pca_mig, "direction", g.dir);
        put(q, c.rau_pca_mig, "pca_place", g.place);
        send(c.rau_pca_mig, 0, q, none);
        mig_q_.pop_front();
      }
    }
    if (has(c.pca_done, 0)) {
      const Bits m = take(c.pca_done, 0).payload;
      const unsigned w = unsigned(get(m, c.pca_done, "warp_id"));
      const unsigned dir = unsigned(get(m, c.pca_done, "direction"));
      if (dir == 0 && demoting_.count(w) && slot_of_.count(w)) {
        // PCA holds both halves: OOE frees the warp's registers now and
        // not before (V-27), and the slot goes to the oldest ready warp.
        alloc_q_.push_back({allocMsg(w, slot_of_[w], kAllocFree), -1});
        free_.insert(slot_of_[w]);
        demoted_slot_.insert(slot_of_[w]);
        slot_of_.erase(w);
        parked_.push_back(w);
        demoting_.erase(w);
        k_.parked[orc(w)].done = true;
        k_.checkParked(orc(w));
        k_.hit("parked");
      } else if (dir == 1 && restore_busy_ && slot_of_.count(w)) {
        // Every row written: the warp may issue (A-64).
        alloc_q_.push_back({allocMsg(w, slot_of_[w], 3), -1});   // restore-activate
        syuOp(kSyuRestore, w);
        places_.insert(place_of_[w]);
        place_of_.erase(w);
        restore_busy_ = false;
        restored_.insert(w);
        k_.parked[orc(w)].restored = true;
        k_.hit("restored");
      } else {
        k_.fail("rau: PCA acks a migration of warp %u (direction %u) that RAU did not start", w, dir);
      }
    }
  }

  void work() override {
    const Ch &c = ch();
    const uint64_t none = makeUid(IdClass::kNone, 0);
    if (!armed_) {
      armed_ = true;
      c0_ = now_;
      for (unsigned x : {c.ooe_status, c.ooe_drained, c.pca_done, c.miu_ready, c.syu_rau, c.cru_rau_cfg,
                         c.cru_rau_grid, c.spm_zero_done})
        creditAtLanding(x);
    }
    cfg();   // before the grid's beat of the same cycle (WA-27 (2))
    gridWork();
    status();
    // AR 457: never more than CCV_RAU_MIG_MAX migrations in flight.
    if (concurrent_ && migsInFlight() > mig_max_)
      k_.fail("rau: %zu migrations in flight, past CCV_RAU_MIG_MAX (%u)", migsInFlight(), mig_max_);
    if (migsInFlight() > 1) k_.hit("rau_mig_overlap");
    killStep();
    if (kill_ != Kill::kNone || mce_kill_) {
      // Nothing launches or moves meanwhile. Reports about warps being
      // killed (ready, drained, a migration's ack) are taken and dropped.
      if (has(c.miu_ready, 0)) take(c.miu_ready, 0);
      if (has(c.syu_rau, 0)) take(c.syu_rau, 0);
      if (has(c.ooe_drained, 0)) take(c.ooe_drained, 0);
      if (has(c.pca_done, 0)) take(c.pca_done, 0);
      return;
    }
    // CCV_RAU_DEMOTE=at:<cycle>: a stimulus, not a policy. Every resident
    // warp is demoted at that cycle, wherever its retirement stands, so a
    // sweep of the cycle lands a demotion between a cracked instruction's
    // uops (AR's response TI-36). The cycle counts as if the first launch
    // came in RAU's first cycle, as it did before the grid and the reset
    // zero went ahead of it (task 118), so a sweep's cycles keep their place.
    if (policy_.compare(0, 3, "at:") == 0 && t_open_ != ~uint64_t(0) &&
        now_ - t_open_ + c0_ == std::strtoull(policy_.c_str() + 3, nullptr, 0)) {
      std::vector<unsigned> res;
      for (const auto &kv : slot_of_) res.push_back(kv.first);
      for (unsigned w : res) demote(w);
    }
    migration();
    place();
    if (!alloc_q_.empty() && can(c.rau_ooe, 0)) {
      send(c.rau_ooe, 0, alloc_q_.front().m, none);
      // A launch's CTA and FET's launch follow its own allocation.
      for (Launch &l : launch_q_)
        if (int(l.w) == alloc_q_.front().launch) l.cta = true;
      alloc_q_.pop_front();
    }
    // Launch last, once the warp's allocation is sent, so its registers
    // exist before its first instruction can reach them.
    if (!launch_q_.empty() && launch_q_.front().cta) {
      Launch &l = launch_q_.front();
      // The CTA's configuration goes to MIU once, with its first warp.
      const unsigned cs = ctaSlot(l.w);
      const bool first = !cta_sent_.count(cs);
      if ((!first || can(c.rau_miu, 0)) && can(c.rau_fet, 0)) {
        if (first) {
          Bits a = msgOf(c.rau_miu);
          put(a, c.rau_miu, "cta_slot", cs);
          // F-RO's .const range (TI-26), the launch block MIU's window
          // table fills from (TI-31) and the context's local_base (TI-47):
          // the grid descriptor's beats 6, 7, 5 and 8 (task 118).
          put(a, c.rau_miu, "const_base", grid_[6]);
          put(a, c.rau_miu, "const_limit", grid_[7]);
          put(a, c.rau_miu, "launch_block_addr", grid_[5]);
          put(a, c.rau_miu, "local_base", grid_[8]);
          // The CTA's .shared region (regionOf).
          put(a, c.rau_miu, "spm_base", regionOf(cs).base);
          put(a, c.rau_miu, "spm_limit", regionOf(cs).limit);
          send(c.rau_miu, 0, a, none);
          cta_sent_.insert(cs);
          syuOp(kSyuAlloc, l.w);   // the CTA's barriers, before any warp of it runs
        }
        const Oracle &o = k_.orcs[orc(l.w)];
        Bits f = msgOf(c.rau_fet);
        put(f, c.rau_fet, "warp_id", l.w);
        put(f, c.rau_fet, "tier1_id", l.slot);
        put(f, c.rau_fet, "cta_slot", cs);
        put(f, c.rau_fet, "start_pc", grid_[2]);   // the descriptor's entry PC
        // The warp's lanes (AR's responses TI-27 (a), rev 134): [0, n), n
        // the CTA's threads past this warp's first, T - 32 x warp_in_cta, at
        // most 32. T is the launch's, which ccv-sim was run with.
        // whole-cta-mask: every warp takes the CTA's first warp's lanes.
        const unsigned first = k_.brk == "whole-cta-mask" ? 0 : 32 * o.warp_in_cta;
        const unsigned n = !o.threads ? kLanes : o.threads <= first ? 0 : std::min(o.threads - first, kLanes);
        put(f, c.rau_fet, "live_mask", n == kLanes ? ~0u : (1u << n) - 1);
        putCodeBounds(f, c.rau_fet);
        send(c.rau_fet, 0, f, none);
        launch_q_.pop_front();
      }
    }
  }
  bool busy() const override {
    return !waiting_.empty() || !queued_.empty() || !launch_q_.empty() || !alloc_q_.empty() || !mig_q_.empty() ||
           !demote_q_.empty() || !demoting_.empty() || restore_busy_ || (restore_ && !parked_.empty()) ||
           !exited_.empty() || kill_ != Kill::kNone || !syu_q_.empty() ||
           // the launch path (task 118)
           !gbeats_.empty() || !evt_q_.empty() || !zq_.empty() || !dirty_.empty() || !drain_wait_.empty();
  }
};

// ---- PCA: the parked contexts ------------------------------------------------------

/// Demotion (TI-24): PCA takes a warp's rows from RCU and its PC groups
/// from FET, and acks once it holds both. The rows are whole when the
/// predicate row (mig_row CCV_GPRS) lands, which RCU sends last (TI-24 (4)).
/// Restore: on RAU's command (direction 1) PCA sends the place's rows back
/// to RCU and its PCs to FET, and acks once every row is written (A-64).
class Pca : public Stub {
public:
  using Stub::Stub;
  const char *kind() const override { return "pca"; }

private:
  /// A demotion in progress, by warp until RAU's command names its place:
  /// the rows, the PCs, and the command, in any order.
  struct Ctx {
    std::map<unsigned, std::array<uint32_t, kLanes>> rows;
    bool preds = false, pcs = false, cmd = false;
    unsigned place = 0;
    Bits pc_msg;
    uint64_t pc_tid = 0;
  };
  std::map<unsigned, Ctx> ctx_;
  /// The parked array, by place: the rows, and the PCs as FET sent them,
  /// with the trace identity FET's message carried (a trace-driven FET's
  /// place in the oracle's order, trace-only).
  struct Place { unsigned warp = 0; std::map<unsigned, std::array<uint32_t, kLanes>> rows; Bits pcs; uint64_t tid = 0; };
  std::map<unsigned, Place> array_;
  /// Acks to RAU, warp and direction.
  std::deque<std::pair<unsigned, unsigned>> done_;
  /// A restore in progress (TI-24 (1)): its rows to RCU in their saved
  /// order, the predicate row last, its PCs to FET, then the ack once every
  /// row's credit is home, which is when RCU has written it (TI-13).
  struct Out { unsigned w; std::deque<Bits> rows; bool pcs_sent = false; Bits pcs; uint64_t tid; unsigned beat = 0; };
  /// A demotion's beats from FET (FA-8): gathered in order, checked.
  ccv::mig::Gather fet_in_;
  /// The next restore beat to send: beats in order, one a cycle, a credit
  /// each. Control mig-beat-order: beats 0 and 1 go swapped, which FET's
  /// gather must refuse. Returns true once the last has gone.
  bool sendPcBeat(Out &o) {
    unsigned i = o.beat;
    if (k_.brk == "mig-beat-order" && i < 2) i ^= 1u;
    send(ch().pca_fet, 0, migBeatMsg(ch().pca_fet, o.w, i, o.pcs), o.tid);
    return ++o.beat == ccv::mig::kBeats;
  }
  std::deque<Out> out_;
  uint64_t hold_until_ = 0;            ///< early-restore-done's delay

  /// A kill drops every killed warp's context, parked or moving (V-24),
  /// and every row, PC group or demotion command of a killed warp that
  /// lands while the kill is pending: one already on its link when the
  /// kill came would otherwise make the context anew, and PCA would never
  /// be quiet (WI re:MI-149 (2); the PCA model drops them too, PI-7).
  /// Taking it returns its credit. After the ack a warp may be launched and
  /// demoted afresh, so its next command is taken. Control
  /// pca-kill-keeps-late: a late arrival is filed as before.
  uint32_t dead_ = 0;
  bool dropDead(unsigned w) {
    if (!(dead_ >> (w & 31) & 1u)) return false;
    if (!killPending()) { dead_ &= ~(1u << (w & 31)); return false; }
    if (k_.brk == "pca-kill-keeps-late") return false;
    k_.hit("pca_kill_drop");
    return true;
  }
  void onKill(uint32_t mask, unsigned) override {
    dead_ |= mask;
    for (unsigned b = 0; b != 32; ++b)
      if (mask >> b & 1u) fet_in_.drop(b);
    for (auto it = ctx_.begin(); it != ctx_.end();)
      it = mask >> (it->first & 31) & 1u ? ctx_.erase(it) : std::next(it);
    for (auto it = array_.begin(); it != array_.end();)
      it = mask >> (it->second.warp & 31) & 1u ? array_.erase(it) : std::next(it);
    for (auto it = out_.begin(); it != out_.end();)
      it = mask >> (it->w & 31) & 1u ? out_.erase(it) : std::next(it);
    for (auto it = done_.begin(); it != done_.end();)
      it = mask >> (it->first & 31) & 1u ? done_.erase(it) : std::next(it);
  }

  void work() override {
    const Ch &c = ch();
    const uint64_t none = makeUid(IdClass::kNone, 0);
    if (has(c.rau_pca_mig, 0)) {
      const Bits m = take(c.rau_pca_mig, 0).payload;
      const unsigned w = unsigned(get(m, c.rau_pca_mig, "warp_id"));
      const unsigned pl = unsigned(get(m, c.rau_pca_mig, "pca_place"));
      if (get(m, c.rau_pca_mig, "direction") == 0 && dropDead(w)) {
        // a killed warp's late command: dropped (dropDead)
      } else if (get(m, c.rau_pca_mig, "direction") == 0) {
        if (pl >= ccv::kPcaPlaces) k_.fail("pca: place %u is past CCV_PCA_PLACES (%u)", pl, ccv::kPcaPlaces);
        if (array_.count(pl)) k_.fail("pca: place %u is already held, by warp %u", pl, array_[pl].warp);
        // or claimed by a demotion still arriving
        for (auto &[v, x] : ctx_)
          if (v != w && x.cmd && x.place == pl)
            k_.fail("pca: place %u is already held, by warp %u", pl, v);
        ctx_[w].cmd = true;
        ctx_[w].place = pl;
        check(w);
      } else {
        auto a = array_.find(pl);
        if (a == array_.end() || a->second.warp != w) {
          k_.fail("pca: a restore of warp %u from place %u, which does not hold it", w, pl);
        } else {
          Out o{w, {}, false, a->second.pcs, a->second.tid};
          const unsigned dl = field(c.pca_rcu, "row_data").lsb;
          for (auto &[r, row] : a->second.rows) {      // ascending: GPR rows, then predicates
            Bits b = msgOf(c.pca_rcu);
            put(b, c.pca_rcu, "warp_id", w);
            put(b, c.pca_rcu, "mig_row", r);
            for (unsigned l = 0; l != kLanes; ++l) b.set(dl + 32 * l, 32, row[l]);
            o.rows.push_back(b);
          }
          // pca-row-order: the GPR rows renumbered last to first, so RCU
          // writes each into another register's row.
          if (k_.brk == "pca-row-order" && o.rows.size() > 2) {
            std::vector<unsigned> rs;
            for (auto &[r, row] : a->second.rows) if (r < kArchGprs) rs.push_back(r);
            for (size_t i = 0; i != rs.size(); ++i) put(o.rows[i], c.pca_rcu, "mig_row", rs[rs.size() - 1 - i]);
          }
          out_.push_back(o);
          array_.erase(a);
        }
      }
    }
    if (has(c.rcu_pca, 0)) {
      const Bits m = take(c.rcu_pca, 0).payload;
      const unsigned w = unsigned(get(m, c.rcu_pca, "warp_id"));
      const unsigned r = unsigned(get(m, c.rcu_pca, "mig_row"));
      const unsigned dl = field(c.rcu_pca, "row_data").lsb;
      std::array<uint32_t, kLanes> row{};
      for (unsigned l = 0; l != kLanes; ++l) row[l] = uint32_t(m.get(dl + 32 * l, 32));
      if (!dropDead(w)) {
      Ctx &x = ctx_[w];
      x.rows[r] = row;
      k_.parked[k_.orcIdx(w)].rows[r] = row;
      if (r >= kArchGprs) x.preds = true;
      check(w);
      }
    }
    if (has(c.fet_pca, 0)) {
      const Receiver::Msg mm = take(c.fet_pca, 0);
      const Bits &mb = mm.payload;
      const unsigned w = unsigned(get(mb, c.fet_pca, "warp_id"));
      Bits m;
      std::string err;
      bool whole = false;
      if (dropDead(w)) {
        fet_in_.drop(w);   // a killed warp's beats drop with its rows (PI-31)
      } else {
        whole = fet_in_.take(w, unsigned(get(mb, c.fet_pca, "mig_beat_idx")), migBeatData(mb, c.fet_pca), m,
                             err);
        if (!err.empty()) k_.fail("pca: FET's demotion beats: %s", err.c_str());
      }
      if (whole) {
      // The PCs, as FET sent them (IS-17): recorded per lane for the check.
      const ccv::mig::State st = ccv::mig::unpack(m);
      for (unsigned l = 0; l != kLanes; ++l)
        k_.parked[k_.orcIdx(w)].lane_pc[l] = st.pc_upper << ccv::kWPcWindow | st.lane_pc[l] << 1;
      Ctx &x = ctx_[w];
      x.pcs = true;
      x.pc_msg = m;
      x.pc_tid = mm.tid;
      check(w);
      }
    }
    // A restore: one row a cycle, then the PCs, then the ack.
    // early-restore-done: the PCs and the ack first, the rows 40 cycles
    // later, so the restored warp reads registers RCU has not written.
    if (!out_.empty() && k_.brk == "early-restore-done" && !out_.front().pcs_sent) {
      Out &o = out_.front();
      if (can(c.pca_fet, 0) && sendPcBeat(o)) {
        o.pcs_sent = true;
        done_.push_back({o.w, 1});
        hold_until_ = now_ + 40;
      }
    } else if (!out_.empty() && now_ < hold_until_) {
      // held
    } else if (!out_.empty()) {
      Out &o = out_.front();
      if (!o.rows.empty()) {
        if (can(c.pca_rcu, 0)) {
          send(c.pca_rcu, 0, o.rows.front(), none);
          o.rows.pop_front();
        }
      } else if (!o.pcs_sent) {
        if (can(c.pca_fet, 0) && sendPcBeat(o)) o.pcs_sent = true;
      } else if (k_.brk == "early-restore-done") {
        out_.pop_front();                   // acked already, with the PCs
      } else if (allHome(c.pca_rcu, 0)) {
        done_.push_back({o.w, 1});
        out_.pop_front();
      }
    }
    if (!done_.empty() && can(c.pca_done, 0)) {
      Bits d = msgOf(c.pca_done);
      put(d, c.pca_done, "warp_id", done_.front().first);
      put(d, c.pca_done, "direction", done_.front().second);
      send(c.pca_done, 0, d, none);
      done_.pop_front();
    }
  }
  /// Whole once the rows (the predicate row is last), the PCs and the
  /// command have all come: filed at the place, and acked.
  void check(unsigned w) {
    Ctx &x = ctx_[w];
    if (!x.preds || !x.pcs || !x.cmd) return;
    Place &p = array_[x.place];
    p.warp = w;
    p.rows = x.rows;
    p.pcs = x.pc_msg;
    p.tid = x.pc_tid;
    ctx_.erase(w);
    done_.push_back({w, 0});
  }
  bool busy() const override { return !done_.empty() || !ctx_.empty() || !out_.empty(); }
};

// ---- CRU: takes a warp's fault --------------------------------------------------

/// A fault OOE took at retirement (ccv_ooe_cru_fault) ends its warp here
/// (TI-26). CRU's record and the kill it leads to (RAU's kill_req) are the
/// CRU session's to build; this stub checks the report against the fault
/// ccv-sim ended the warp's run with: cause, pc, lanes and address.
///
/// The machine check (AR 370; DA rev 124; ISA v1.9 O-86): DCU's ue level on
/// ccv_dcu_cru_err latches MACHINE_CHECK, sends RAU the kill of every grid
/// (ccv_cru_rau_cfg: kill_req, kill_grid all ones), and writes F-MACHINE
/// into the record of every live warp not yet written (no PC, lanes or
/// address: not applicable). A record already written stays (first fault);
/// a fault OOE reports after the machine check finds it written and is
/// dropped. Controls: mce-ignore (CRU never takes the ue), mce-no-record
/// (it writes no record), mce-no-kill (it never asks RAU for the kill).
///
/// The host launch path (Q-50; WA-1, WA-7, WA-27, AR 468, AR 479; task 118):
/// CRU sends RAU one full cfg, the image of its CSRs, after the reset hold
/// and before its first grid beat, then the kernel's grid, the host's launch
/// description (the kernel's runs, launch.txt's entry and .shared), as nine
/// beats on ccv_cru_rau_grid, a credit each. It counts RAU's grid events
/// against CCV_P_GRID_ENTRIES: an entry is taken when beat 0 goes and given
/// back on done, killed or error, never more live than that, and an event
/// for a grid CRU has no record of fails the run. The CSRs the host would
/// write come from the knobs, as neither host models the CSR star (TI-691
/// (12)): progress_threshold is CCV_RAU_P (0, the guard off), demotion_
/// threshold CCV_RAU_DEMOTION_THRESHOLD (CCV_DEMOTION_THRESHOLD by
/// default), 0 under CCV_RAU_FALLBACK=off, which turns the time fallback off.
class Cru : public Stub {
public:
  Cru(int inst, Kernel &k) : Stub(inst, k), chan_(chanId("ccv_ooe_cru_fault")) {}
  const char *kind() const override { return "cru"; }

private:
  const unsigned chan_;
  bool mce_ = false, kill_sent_ = false;
  // PF-66 (TI-830, AR 527): IRQ_PENDING [0] done, [1] killed, [2] launch
  // error, [3] machine check, each set by its event's pulse; IRQ_MASK from
  // CCV_CRU_IRQ_MASK (no CSR star model, TI-691 (12)), default its reset,
  // every cause masked; DONE_TAG's tag and more-than-one; host_irq the
  // registered OR of PENDING & ~MASK. seen_ records the causes apart from
  // PENDING, so a line no unmasked cause explains fails (control irq-early).
  unsigned irq_pend_ = 0, irq_seen_ = 0, irq_tag_ = 0;
  bool irq_more_ = false, irq_any_ = false, irq_line_ = false;
  const unsigned irq_mask_ = unsigned(knob("CCV_CRU_IRQ_MASK", 0xF)) & 0xFu;
  void irqEvt(unsigned bit, int tag = -1) {
    irq_pend_ |= 1u << bit;
    irq_seen_ |= 1u << bit;
    if (tag >= 0) {           // done or killed: DONE_TAG
      if (irq_any_) irq_more_ = true;
      irq_any_ = true;
      irq_tag_ = unsigned(tag);
    }
  }
  void irqTick() {
    if (irq_line_ && !(irq_seen_ & ~irq_mask_ & 0xFu))
      k_.fail("cru: host_irq high with no unmasked cause (IRQ_PENDING %x, mask %x)", irq_pend_, irq_mask_);
    if (irq_line_) k_.hit("host_irq");
    irq_line_ = (irq_pend_ & ~irq_mask_ & 0xFu) != 0;
    fabOut("host_irq", irq_line_ ? 1 : 0);
  }
  static uint64_t knob(const char *n, uint64_t d) {
    const char *v = std::getenv(n);
    return v && *v ? std::strtoull(v, nullptr, 0) : d;
  }
  /// The full cfg, CRU's CSRs as RAU latches them whole (WA-27 (2)); kill_req
  /// a one-message pulse, kill_grid all ones on the machine check.
  Bits cfgMsg(bool kill, uint64_t grid = ~uint64_t(0)) const {
    const Ch &c = ch();
    Bits r = msgOf(c.cru_rau_cfg);
    const char *fb = std::getenv("CCV_RAU_FALLBACK");
    const bool fallback = !(fb && std::string(fb) == "off");
    put(r, c.cru_rau_cfg, "demotion_threshold",
        fallback ? knob("CCV_RAU_DEMOTION_THRESHOLD", ccv::prov::kDemotionThreshold) : 0);
    put(r, c.cru_rau_cfg, "progress_threshold", knob("CCV_RAU_P", ccv::prov::kProgressThreshold));
    put(r, c.cru_rau_cfg, "launch_enable", le_ ? 1 : 0);
    put(r, c.cru_rau_cfg, "asid", 0);
    put(r, c.cru_rau_cfg, "kill_req", kill ? 1 : 0);
    put(r, c.cru_rau_cfg, "kill_grid", kill ? grid : 0);
    return r;
  }
  /// The host's timed commands, CCV_CRU_SCRIPT (WI-32; WA-26 (6), TI-691
  /// (6)): lines by newline or ';', in cycle order, each one of
  ///   <cycle> kill <tag>             the cfg with kill_req and kill_grid =
  ///                                  tag, ahead of that cycle's grid beat
  ///                                  (AR 479 (3)); a tag that holds no entry
  ///                                  and is not staged is refused, a failure
  ///   <cycle> launch_enable <0|1>    the cfg with launch_enable so
  ///   <cycle> grid <tag> [T=n] [smem=granules] [bars=n] [asid=n] error <cause>
  ///                                  a descriptor, the kernel's with those
  ///                                  fields set, queued behind any other,
  ///                                  which RAU must refuse with grid_evt
  ///                                  error and that cause (0 T, 1 SPM, 2
  ///                                  barriers, 3 a live or reserved tag, 4 a
  ///                                  stale asid); anything else fails, and a
  ///                                  refusal that never comes hangs the run
  /// A second grid RAU accepts, the zero-CTA grid's included, waits on the
  /// multi-grid harness (WI-40).
  enum class Verb { kKill, kLaunchEnable, kGrid };
  struct Cmd {
    uint64_t at = 0;
    Verb verb = Verb::kKill;
    unsigned tag = 0;
    int64_t T = -1, smem = -1, bars = -1, asid = -1;
    int expect = -1;
  };
  std::vector<Cmd> script_ = parseScript();
  size_t sc_ = 0;                     ///< the next command
  std::set<unsigned> host_killed_;    ///< tags a script kill named
  bool le_ = true;                    ///< the cfg's launch_enable
  std::vector<Cmd> parseScript() const {
    std::vector<Cmd> r;
    const char *e = std::getenv("CCV_CRU_SCRIPT");
    if (!e || !*e) return r;
    std::string t(e);
    for (char &ch : t) if (ch == ';') ch = '\n';
    std::istringstream in(t);
    std::string line;
    while (std::getline(in, line)) {
      std::istringstream ls(line);
      std::string verb;
      Cmd c{};
      if (!(ls >> c.at)) continue;   // a blank line
      bool good = bool(ls >> verb >> c.tag);
      if (good && verb == "kill") {
        c.verb = Verb::kKill;
      } else if (good && verb == "launch_enable" && c.tag <= 1) {
        c.verb = Verb::kLaunchEnable;
      } else if (good && verb == "grid") {
        c.verb = Verb::kGrid;
        std::string w;
        while (ls >> w) {
          const size_t eq = w.find('=');
          if (w == "error") {
            good = bool(ls >> c.expect) && c.expect >= 0 && c.expect <= 4;
            continue;
          }
          if (eq == std::string::npos) { good = false; break; }
          const std::string key = w.substr(0, eq);
          const int64_t v = std::strtoll(w.c_str() + eq + 1, nullptr, 0);
          if (key == "T") c.T = v;
          else if (key == "smem") c.smem = v;
          else if (key == "bars") c.bars = v;
          else if (key == "asid") c.asid = v;
          else good = false;
        }
        good = good && c.expect >= 0;
      } else {
        good = false;
      }
      if (!good) {
        k_.fail("cru: CCV_CRU_SCRIPT line '%s' is not '<cycle> kill <tag>', '<cycle> launch_enable "
                "<0|1>' or '<cycle> grid <tag> [field=n...] error <cause>'", line.c_str());
        continue;
      }
      if (!r.empty() && c.at < r.back().at)
        k_.fail("cru: CCV_CRU_SCRIPT line '%s' runs before the line ahead of it", line.c_str());
      r.push_back(c);
    }
    return r;
  }
  /// Sends the script's command due this cycle, if the cfg channel takes it;
  /// true when it went (nothing else goes on the cfg this cycle).
  bool hostCommand() {
    const Ch &c = ch();
    if (sc_ == script_.size() || script_[sc_].at > now_) return false;
    if (script_[sc_].verb == Verb::kGrid) {   // queued behind the descriptors ahead of it
      const Cmd &g = script_[sc_++];
      Desc d{beats_, g.tag, g.expect};
      auto setf = [&](unsigned lsb, unsigned w, int64_t v) {
        if (v < 0) return;
        const uint64_t m = ((uint64_t(1) << w) - 1) << lsb;
        d.beats[0] = (d.beats[0] & ~m) | (uint64_t(v) << lsb & m);
      };
      setf(0, 8, g.tag);
      setf(8, 8, g.asid);
      setf(16, 11, g.T);
      setf(27, 5, g.bars);
      setf(32, 11, g.smem);
      descq_.push_back(d);
      k_.hit("cru_script_grid");
      return false;
    }
    if (!can(c.cru_rau_cfg, 0)) return false;
    const Cmd cmd = script_[sc_++];
    if (cmd.verb == Verb::kLaunchEnable) {
      le_ = cmd.tag != 0;
      send(c.cru_rau_cfg, 0, cfgMsg(false), makeUid(IdClass::kNone, 0));
      k_.hit(le_ ? "cru_script_launch_on" : "cru_script_launch_off");
      return true;
    }
    if (!live_.count(cmd.tag)) {
      k_.fail("cru: CCV_CRU_SCRIPT kills host tag %u at cycle %llu, which holds no entry and is "
              "not staged", cmd.tag, (unsigned long long)cmd.at);
      return false;
    }
    send(c.cru_rau_cfg, 0, cfgMsg(true, cmd.tag), makeUid(IdClass::kNone, 0));
    host_killed_.insert(cmd.tag);
    k_.host_kill = true;
    k_.hit("cru_script_kill");
    return true;
  }
  /// DCU's prefetcher settings, written as the host would (AR 512, TI-783;
  /// MA's map, DI-196): after reset, for each register a CCV_DCU_PF* setting
  /// names, read it, set those fields, write it and read it back, one access
  /// outstanding on ccv_cru_dcu_cfg. Nothing goes when no setting is given
  /// (MA's dcu_p1 has no config port). CCV_CRU_CFG_PROBE=1 also moves
  /// PF_SHAPE's distance and back, each read back: the write-then-read
  /// control, since DCU's model reads the same settings at its reset, so a
  /// read-back of them alone proves no write landed. --break cru-cfg-no-write
  /// sends no write, and the probe's read-back refuses it.
  /// CCV_DCU_PF_STREAMS is the table's size, DCU's own setting, not
  /// PF_SHAPE's STREAMS_USED (MA's re:TI-788, DI-206): CRU writes no field
  /// for it.
  struct CfgField { const char *env; unsigned reg, lo, bits; };
  static constexpr CfgField kCfgFields[] = {
      {"CCV_DCU_PF", 0, 0, 1},          {"CCV_DCU_PF_MODE", 0, 1, 1},
      {"CCV_DCU_PF_INSERT", 0, 2, 1},   {"CCV_DCU_PF_THROTTLE", 0, 3, 1},
      {"CCV_DCU_PF_PROMOTE", 0, 4, 1},  {"CCV_DCU_PF_TRAIN_ST", 0, 5, 1},
      {"CCV_DCU_PF_DEGREE", 1, 0, 3},   {"CCV_DCU_PF_DISTANCE", 1, 8, 6},
      {"CCV_DCU_PF_STRIDE_MAX", 1, 16, 3}, {"CCV_DCU_PF_TRAIN", 1, 20, 2},
      {"CCV_DCU_PF_INFLIGHT", 2, 0, 5},
      {"CCV_DCU_PF_RESERVE", 2, 8, 5},  {"CCV_DCU_PF_QUEUE", 2, 16, 3},
      {"CCV_DCU_PF_EPOCH", 3, 0, 4},    {"CCV_DCU_PF_ACC_LO", 3, 8, 7},
      {"CCV_DCU_PF_ACC_HI", 3, 16, 7}};
  /// A field's register value from its setting: MODE nl and INSERT lru are
  /// 1, EPOCH is held as its log2.
  static uint32_t cfgValue(const CfgField &f, const char *v) {
    const std::string s(v);
    if (std::string(f.env) == "CCV_DCU_PF_MODE") return s == "nl";
    if (std::string(f.env) == "CCV_DCU_PF_INSERT") return s != "mru";
    uint64_t n = std::strtoull(v, nullptr, 0);
    if (std::string(f.env) == "CCV_DCU_PF_EPOCH") {
      unsigned lg = 0;
      while (lg < 15 && (2ull << lg) <= n) ++lg;
      return lg;
    }
    return uint32_t(n);
  }
  /// One step of the sequence: a read (into got_, checked against want when
  /// check), or a write of the register's last read value with set's fields.
  struct CfgStep { bool wr; unsigned reg; uint32_t mask, set; bool check; };
  std::deque<CfgStep> cfg_q_ = cfgPlan();
  bool cfg_wait_ = false;
  CfgStep cfg_cur_{};
  uint32_t cfg_got_[4] = {}, cfg_want_[4] = {};
  std::deque<CfgStep> cfgPlan() const {
    std::deque<CfgStep> q;
    uint32_t mask[4] = {}, set[4] = {};
    for (const CfgField &f : kCfgFields)
      if (const char *v = std::getenv(f.env); v && *v) {
        const uint32_t m = ((1u << f.bits) - 1) << f.lo;
        mask[f.reg] |= m;
        set[f.reg] = (set[f.reg] & ~m) | (cfgValue(f, v) << f.lo & m);
      }
    for (unsigned r = 0; r != 4; ++r)
      if (mask[r]) {
        q.push_back({false, r, 0, 0, false});
        q.push_back({true, r, mask[r], set[r], false});
        q.push_back({false, r, mask[r], 0, true});
      }
    const char *p = std::getenv("CCV_CRU_CFG_PROBE");
    if (p && std::string(p) == "1") {
      // PF_SHAPE's distance (bits 13:8, 1 to 63) moved by one, then back.
      q.push_back({false, 1, 0, 0, false});
      q.push_back({true, 1, 0x3f00, ~0u, false});   // set ~0: the probe's value
      q.push_back({false, 1, 0x3f00, 0, true});
      q.push_back({true, 1, 0x3f00, ~1u, false});   // set ~1: the value first read
      q.push_back({false, 1, 0x3f00, 0, true});
    }
    return q;
  }
  void dcuCfg() {
    const Ch &c = ch();
    if (cfg_wait_) {
      if (!has(c.dcu_cru_cfg_rsp, 0)) return;
      const uint32_t d = uint32_t(get(take(c.dcu_cru_cfg_rsp, 0).payload, c.dcu_cru_cfg_rsp, "cfg_rdata"));
      cfg_wait_ = false;
      if (cfg_cur_.wr) return;
      const unsigned r = cfg_cur_.reg;
      if (cfg_cur_.check && (d & cfg_cur_.mask) != (cfg_want_[r] & cfg_cur_.mask))
        k_.fail("cru: DCU config register 0x%02x reads %08x after CRU wrote %08x (mask %08x)", r,
                d, cfg_want_[r], cfg_cur_.mask);
      else if (cfg_cur_.check)
        k_.hit("cru_cfg_readback");
      if (!cfg_cur_.check) cfg_got_[r] = d;
      return;
    }
    while (!cfg_q_.empty() && can(c.cru_dcu_cfg, 0)) {
      CfgStep s = cfg_q_.front();
      cfg_q_.pop_front();
      uint32_t w = 0;
      if (s.wr) {
        const uint32_t first = cfg_got_[s.reg];
        uint32_t val = s.set;
        if (s.set == ~0u) {   // the probe: distance + 1, kept within 1 to 63
          const uint32_t d = (first >> 8 & 0x3f) % 63 + 1;
          val = d << 8;
          cfg_probe_orig_ = first;   // the value the second write restores
        } else if (s.set == ~1u) {
          val = cfg_probe_orig_;
        }
        w = (first & ~s.mask) | (val & s.mask);
        cfg_want_[s.reg] = w;
        k_.hit("cru_cfg_write");
        if (k_.brk == "cru-cfg-no-write") continue;   // the control: no write goes
      }
      Bits m = msgOf(c.cru_dcu_cfg);
      put(m, c.cru_dcu_cfg, "cfg_op", s.wr ? 1 : 0);
      put(m, c.cru_dcu_cfg, "cfg_addr", s.reg);
      put(m, c.cru_dcu_cfg, "cfg_wdata", w);
      send(c.cru_dcu_cfg, 0, m, makeUid(IdClass::kNone, 0));
      cfg_cur_ = s;
      cfg_wait_ = true;
      return;
    }
  }
  uint32_t cfg_probe_orig_ = 0;
  bool cfg_sent_ = false;
  /// The grid's nine beats (schema ccv_cru_rau_grid), built once.
  std::vector<uint64_t> beats_;
  /// The descriptors to send, in order: the kernel's, then the script's.
  struct Desc { std::vector<uint64_t> beats; unsigned tag; int expect; };
  std::deque<Desc> descq_;
  unsigned beat_ = 0;                 ///< the head descriptor's next beat
  bool staged_ = false;               ///< sent whole, no accepted or error yet
  unsigned free_ = ccv::prov::kGridEntries;   ///< CRU's free-entry count (AR 468)
  std::multiset<unsigned> live_;      ///< host tags holding an entry or staged, once each
  std::multimap<unsigned, int> expect_;   ///< script grids sent, the cause each must be refused with
  static constexpr unsigned kTag = 0; ///< the kernel's grid's host tag
  void buildGrid() {
    const Ch &c = ch();
    const Oracle &o = k_.orcs[0];
    unsigned warps0 = 0;   // the warps of the first CTA
    for (unsigned w = 0; w != k_.orcs.size(); ++w) warps0 += k_.cta_of[w] == 0;
    const uint64_t T = o.threads ? o.threads : 32ull * warps0;
    // .shared in 128-byte granules: launch.txt's; a kernel without one runs
    // at the stub RAU's equal share of SPM a CTA slot (ccv-sim unbounded).
    const uint64_t share = ccv::kSpmBytes >> ccv::prov::kWCtaSlot;
    const uint64_t gran = (k_.shared_bytes ? k_.shared_bytes : share) / 128 +
                          (k_.shared_bytes % 128 ? 1 : 0);
    unsigned first_cta = o.ctaid;
    for (const Oracle &r : k_.orcs) first_cta = std::min(first_cta, r.ctaid);
    beats_.assign(9, 0);
    beats_[0] = uint64_t(kTag) | 0ull << 8 | T << 16 | uint64_t(k_.barriers) << 27 | gran << 32;
    beats_[1] = uint64_t(k_.ctas) | uint64_t(first_cta) << 32;
    beats_[2] = o.code_base + o.entry;
    // The code image's first and last byte addresses, whose bits [47:16]
    // RAU sends as code_bounds' first and last VPN (FA-31 (2)).
    beats_[3] = o.code_base;
    beats_[4] = o.code_base + (o.code.empty() ? 0 : o.code.size() - 1);
    beats_[5] = o.launch_block;
    beats_[6] = o.const_base;
    beats_[7] = o.const_limit;
    uint64_t lb = 0;   // the context's local_base, launch-block word 24 (TI-47)
    for (const auto &w : o.init_mem)
      if (w.first == o.launch_block + 24) lb = w.second;
    beats_[8] = lb & ((uint64_t(1) << 48) - 1);
    descq_.push_back({beats_, kTag, -1});
  }
  void launch() {
    const Ch &c = ch();
    const uint64_t none = makeUid(IdClass::kNone, 0);
    if (!cfg_sent_) {
      if (!can(c.cru_rau_cfg, 0)) return;
      send(c.cru_rau_cfg, 0, cfgMsg(false), none);
      cfg_sent_ = true;
      buildGrid();
      return;   // the first beat after the cfg, never before it
    }
    hostCommand();
    // One descriptor at a time: none while one is staged, none without a
    // free entry (AR 468); all nine beats of one it has started (WA-27 (3)).
    if (!descq_.empty() && (beat_ > 0 || (!staged_ && free_ > 0)) && can(c.cru_rau_grid, 0)) {
      const Desc &d = descq_.front();
      Bits m = msgOf(c.cru_rau_grid);
      put(m, c.cru_rau_grid, "grid_beat_idx", beat_);
      put(m, c.cru_rau_grid, "grid_beat_last", beat_ + 1 == d.beats.size());
      put(m, c.cru_rau_grid, "grid_beat_data", d.beats[beat_]);
      send(c.cru_rau_grid, 0, m, none);
      if (beat_ == 0) {
        if (k_.brk == "irq-early") irq_pend_ |= 1u;   // a done that never came
        --free_;
        live_.insert(d.tag);
        if (d.expect >= 0) expect_.insert({d.tag, d.expect});
      }
      if (++beat_ == d.beats.size()) {
        staged_ = true;
        beat_ = 0;
        descq_.pop_front();
      }
    }
    while (has(c.rau_cru_evt, 0)) {
      const Bits m = take(c.rau_cru_evt, 0).payload;
      const unsigned evt = unsigned(get(m, c.rau_cru_evt, "grid_evt"));
      const unsigned tag = unsigned(get(m, c.rau_cru_evt, "grid_tag"));
      const unsigned cause = unsigned(get(m, c.rau_cru_evt, "grid_cause"));
      if (!live_.count(tag)) {
        k_.fail("cru: grid event %u (cause %u) for host tag %u, which holds no entry and is not staged",
                evt, cause, tag);
        continue;
      }
      // A script's grid (WA-26 (6)): refused with its cause, nothing else.
      auto x = expect_.find(tag);
      // Only a staged grid's answer, accepted or error: the kernel's own grid
      // may hold the same tag (a live-tag refusal) and end meanwhile.
      if (x != expect_.end() && staged_ && (evt == 0 || evt == 2)) {
        const int want = x->second;
        expect_.erase(x);
        if (evt != 2 || int(cause) != want)
          k_.fail("cru: script grid %u answered grid_evt %u cause %u, where error cause %d was due", tag,
                  evt, cause, want);
        else
          k_.hit("cru_script_refused");
        irqEvt(2);
        staged_ = false;
        live_.erase(live_.find(tag));
        ++free_;
        continue;
      }
      if (evt == 0) {          // accepted: moves nothing (WA-27 (3))
        if (!staged_) k_.fail("cru: grid %u accepted twice, or after its error", tag);
        staged_ = false;
        if (cause) k_.fail("cru: grid %u accepted with cause %u, not 0", tag, cause);
      } else {                 // done, error or killed: the entry is back
        if (evt == 1 && staged_) k_.fail("cru: grid %u done before it was accepted", tag);
        if (evt == 1 && cause) k_.fail("cru: grid %u done with cause %u, not 0", tag, cause);
        if (evt == 2) k_.fail("cru: grid %u refused at intake, launch error cause %u", tag, cause);
        if (evt == 1) irqEvt(0, int(tag));
        if (evt == 2) irqEvt(2);
        if (evt == 3) irqEvt(1, int(tag));
        // A grid killed after CRU's own machine check ends with cause 2 (WA re
        // WI on TI-712); CRU sends no host kill, so any other killed is a
        // fault's 1 or RAU's own escalation's 2.
        if (evt == 3 && mce_ && kill_sent_ && cause != 2)
          k_.fail("cru: grid %u killed with cause %u after CRU's machine check, not 2", tag, cause);
        if (evt == 3 && cause == 2) k_.hit("grid_killed_mce");
        // A host kill's cause is 0 (WI-32): only for a grid the script named.
        if (evt == 3 && cause == 0 && !host_killed_.count(tag))
          k_.fail("cru: grid %u killed with cause 0, a host kill, which CRU never sent", tag);
        staged_ = false;
        live_.erase(live_.find(tag));
        if (++free_ > ccv::prov::kGridEntries)
          k_.fail("cru: %u free grid entries, past CCV_P_GRID_ENTRIES", free_);
      }
    }
  }
  void machineCheck() {
    const Ch &c = ch();
    if (has(c.dcu_cru_err, 0)) {
      const Bits m = take(c.dcu_cru_err, 0).payload;
      if (get(m, c.dcu_cru_err, "ue") && !mce_ && k_.brk != "mce-ignore") {
        mce_ = true;
        k_.mce_taken = true;
        irqEvt(3);
        k_.hit("machine_check");
        for (unsigned w = 0; w != k_.orcs.size(); ++w)
          if (!k_.finals.count(w) && !k_.faults.count(w) && k_.brk != "mce-no-record") {
            Kernel::FaultSeen f;
            f.cause = kFaultMachine;
            k_.faults[w] = f;
          }
      }
    }
    if (mce_ && !kill_sent_ && cfg_sent_ && k_.brk != "mce-no-kill" && can(c.cru_rau_cfg, 0)) {
      send(c.cru_rau_cfg, 0, cfgMsg(true), makeUid(IdClass::kNone, 0));
      kill_sent_ = true;
    }
  }
  static unsigned code(const std::string &n) {
    static const char *const names[] = {"", "F-FETCH", "F-ILLEGAL", "F-WIDTH", "F-FORMAT",
                                        "F-ALIGN", "F-ADDR", "F-SHARED", "F-RO", "F-BARRIER",
                                        "F-MACHINE"};
    for (unsigned i = 1; i != sizeof names / sizeof *names; ++i)
      if (n == names[i]) return i;
    return 0;
  }
  /// PF-63 timed waits (SI-2; AR 559, 560): one ccv_syu_cru_wait a cycle,
  /// a deadline per warp context, max(count, 1) + 1 cycles after CRU takes
  /// it; a count of 0 cancels it, never answered. On the deadline CRU
  /// raises cru_twake_valid/id for one context a cycle, lowest first, and
  /// clears it. Break cru-twake-never keeps every deadline unanswered.
  std::array<uint64_t, 32> twake_due_{};   // 0: no deadline
  const unsigned syu_wait_ = chanId("ccv_syu_cru_wait");
  void twake() {
    if (has(syu_wait_, 0)) {
      const Bits m = take(syu_wait_, 0).payload;
      const unsigned w = unsigned(get(m, syu_wait_, "warp_id")) & 31u;
      const uint64_t n = get(m, syu_wait_, "wait_count");
      twake_due_[w] = n ? now_ + std::max<uint64_t>(n, 1) + 1 : 0;
      k_.hit(n ? "cru_twait" : "cru_twait_cancel");
    }
    unsigned w = 32;
    if (k_.brk != "cru-twake-never")
      for (unsigned i = 0; i != 32 && w == 32; ++i)
        if (twake_due_[i] && now_ >= twake_due_[i]) w = i;
    fabOut("cru_twake_valid", w != 32 ? 1 : 0);
    fabOut("cru_twake_id", w != 32 ? w : 0);
    if (w != 32) {
      twake_due_[w] = 0;
      k_.hit("cru_twake");
    }
  }
  void work() override {
    launch();
    machineCheck();
    dcuCfg();
    irqTick();
    twake();
    if (!has(chan_, 0)) return;
    const Bits m = take(chan_, 0).payload;
    Kernel::FaultSeen f;
    const unsigned hw = unsigned(get(m, chan_, "warp_id"));
    // The record is the oracle's the context runs (WI-26 (1)).
    const unsigned w = k_.orcIdx(hw);
    // After the machine check every live record is written: a fault the
    // kill overtook finds its record taken (first fault), and is dropped.
    if (mce_ && k_.faults.count(w) && k_.faults[w].cause == kFaultMachine) return;
    f.cause = unsigned(get(m, chan_, "cause"));
    f.pc = get(m, chan_, "pc");
    f.lanes = uint32_t(get(m, chan_, "lane_mask"));
    f.addr = get(m, chan_, "address");
    // The CTA slot OOE stamps, RAU's for the warp (TI-34).
    const unsigned cs = unsigned(get(m, chan_, "cta_slot"));
    if (k_.cta_slot_of.count(hw) && cs != k_.cta_slot_of[hw])
      k_.fail("cru: warp %u's fault names CTA slot %u; RAU gave it %u", hw, cs, k_.cta_slot_of[hw]);
    if (k_.faults.count(w)) k_.fail("cru: warp %u faults twice", w);
    k_.faults[w] = f;
    k_.hit("fault");
    // chwidth's F-WIDTH from a group other than ccv-sim's (TI-881 (d)).
    if (f.cause == code("F-WIDTH") && (w >= k_.orcs.size() || !k_.orcs[w].faults ||
                                       code(k_.orcs[w].fault.cause) != f.cause || k_.orcs[w].fault.pc != f.pc) &&
        k_.groupDependentAt(w, f.pc, "chwidth's F-WIDTH"))
      return;
    if (w >= k_.orcs.size() || !k_.orcs[w].faults) {
      k_.fail("cru: warp %u faults (cause %u at pc %llx), but ccv-sim ran it to its end", w,
              f.cause, (unsigned long long)f.pc);
      return;
    }
    const Oracle::Fault &o = k_.orcs[w].fault;
    if (f.cause != code(o.cause) || f.pc != o.pc || f.lanes != o.lanes || f.addr != o.addr)
      k_.fail("cru: warp %u fault cause %u pc %llx lanes %08x addr %llx; ccv-sim %s pc %llx "
              "lanes %08x addr %llx", w, f.cause, (unsigned long long)f.pc, f.lanes,
              (unsigned long long)f.addr, o.cause.c_str(), (unsigned long long)o.pc, o.lanes,
              (unsigned long long)o.addr);
  }
  bool busy() const override {
    return !cfg_sent_ || !descq_.empty() || !expect_.empty() || sc_ < script_.size() || cfg_wait_ ||
           !cfg_q_.empty();
  }
};

// ---- SYU: the barrier table --------------------------------------------------------

/// The barrier table (TI-40; SYU spec rev 7, AR's rev 162; O-74's phases,
/// TI-862 (9)). Per warp context: its CTA slot, its live lanes (set from
/// RAU's allocate, cleared by OOE's exit reports), whether it is resident,
/// and per barrier id the lanes whose last arrival's phase is open and the
/// lanes that ever arrived. Per CTA and id: bar.init's count (kind 7; 0, the
/// every-live-lane rule), the arrivals in the open phase, and its parity. A
/// phase completes on the count-th arrival, or, with no count, when every
/// context of the CTA has every live lane arrived (or none live): the
/// pending lanes' arrivals are done, the parity turns, and the waits at that
/// id are looked at again. bar.wait lets a lane go once the phase it last
/// arrived in has completed (at once if it never arrived, O-99);
/// bar.wait.phase once the parity equals the lane's bit of phase_mask. The
/// answer goes where the wait waits: a held wait (a converged warp, OOE
/// holding rename) on ccv_syu_ooe_rel, whole; a parked one on
/// ccv_syu_fet_rel, its lanes as each is let go; and a context not resident
/// to RAU as its readiness on ccv_syu_rau_ready, which also answers a demote
/// at once when the context waits for nothing. A monitor arm (kind 6)
/// changes nothing here: every mwait is answered at once.
///   bar-own-warp   a barrier completes on its own warp's lanes alone
///   bar-no-exit    the exit reports are ignored, so an exited lane is waited for
///   bar-full-last  the CTA's last warp taken as 32 lanes, not RAU's count
class Syu : public Stub {
public:
  using Stub::Stub;
  const char *kind() const override { return "syu"; }

private:
  static constexpr unsigned kIds = 1u << ccv::kWBarId;
  struct Ctx {
    bool valid = false, resident = true;
    unsigned cta = 0;
    uint32_t live = 0;
    /// Per barrier id: the lanes whose last arrival's phase is still open,
    /// and the lanes that have arrived since the CTA started (O-88, O-99).
    std::array<uint32_t, kIds> pend{}, ever{};
    /// A wait not yet answered: its id, whether OOE holds for it, the lanes
    /// still to be released (need), the lanes a held or non-resident answer
    /// names (ans), and for bar.wait.phase each lane's expected parity.
    /// stale: lanes syu-wait-unarrived-parks keeps until the next phase.
    bool waiting = false, held = false, phase = false;
    unsigned wait_id = 0;
    uint32_t need = 0, ans = 0, ps = 0, stale = 0;
  };
  /// Per CTA slot and barrier id (O-74): the count bar.init set (0, every
  /// live lane), the arrivals made in the open phase, and its parity.
  struct Bar { unsigned count = 0, n = 0; bool parity = false; };
  std::array<Ctx, 32> ctx_{};
  std::map<unsigned, std::array<Bar, kIds>> bar_;
  struct Out { unsigned chan; Bits msg; };
  std::deque<Out> out_;

  void answerTo(unsigned w, uint32_t lanes, bool held) {
    const Ch &c = ch();
    if (!ctx_[w].resident) {
      Bits r = msgOf(c.syu_rau);
      put(r, c.syu_rau, "warp_id", w);
      out_.push_back({c.syu_rau, r});
      k_.hit("bar_ready");
    } else if (held) {
      Bits r = msgOf(c.syu_ooe);
      put(r, c.syu_ooe, "warp_id", w);
      out_.push_back({c.syu_ooe, r});
      k_.hit("bar_release");
    } else {
      Bits r = msgOf(c.syu_fet);
      put(r, c.syu_fet, "warp_id", w);
      put(r, c.syu_fet, "lane_mask", lanes);
      out_.push_back({c.syu_fet, r});
      k_.hit("bar_release");
    }
  }
  bool sameCta(unsigned v, unsigned w) const {
    return ctx_[v].valid && ctx_[v].cta == ctx_[w].cta && (k_.brk != "bar-own-warp" || v == w);
  }
  /// The every-live-lane rule: every context of w's CTA has each live lane
  /// arrived in the open phase (or none live), and some lane arrived.
  bool allArrived(unsigned w, unsigned id) const {
    bool any = false;
    for (unsigned v = 0; v != 32; ++v) {
      if (!sameCta(v, w)) continue;
      const Ctx &x = ctx_[v];
      any = any || x.pend[id];
      if ((x.pend[id] | ~x.live) != ~0u) return false;
    }
    return any;
  }
  /// The lanes of v's wait its barrier now lets go.
  uint32_t ready(unsigned v) const {
    const Ctx &x = ctx_[v];
    if (x.phase) {
      const bool par = bar_.at(x.cta)[x.wait_id].parity;
      return x.need & (par ? x.ps : ~x.ps);
    }
    return x.need & ~x.pend[x.wait_id] & ~x.stale;
  }
  /// Answer what v's wait can be answered: a held or non-resident wait once,
  /// whole; a parked one per lane, as its lanes are let go.
  void checkWait(unsigned v) {
    Ctx &x = ctx_[v];
    if (!x.waiting) return;
    const uint32_t r = ready(v);
    if (x.held || !x.resident) {
      if (r != x.need) return;
      x.waiting = false;
      answerTo(v, x.ans, x.held);
    } else if (r) {
      x.need &= ~r;
      answerTo(v, r, false);
      if (!x.need) x.waiting = false;
    }
  }
  /// id's open phase completes in w's CTA: every pending lane's arrival is
  /// done, the parity turns, and the waits at id are looked at again.
  void completePhase(unsigned w, unsigned id) {
    k_.hit("bar_complete");
    k_.barCompleted(w, id);
    Bar &b = bar_[ctx_[w].cta][id];
    b.n = 0;
    b.parity = !b.parity;
    for (unsigned v = 0; v != 32; ++v) {
      if (!sameCta(v, w)) continue;
      ctx_[v].pend[id] = 0;
      if (ctx_[v].wait_id == id) ctx_[v].stale = 0;
    }
    for (unsigned v = 0; v != 32; ++v)
      if (sameCta(v, w) && ctx_[v].waiting && ctx_[v].wait_id == id) checkWait(v);
  }
  void tryComplete(unsigned w, unsigned id) {
    const Bar &b = bar_[ctx_[w].cta][id];
    if (b.count ? b.n >= b.count : allArrived(w, id)) completePhase(w, id);
  }
  /// One wait (bar.wait or bar.wait.phase) of w at id: lanes, issue & guard.
  void startWait(unsigned w, unsigned id, uint32_t issue, uint32_t wait, bool held, bool phase,
                 uint32_t ps, uint32_t stale = 0) {
    Ctx &x = ctx_[w];
    x.waiting = true;
    x.held = held;
    x.phase = phase;
    x.wait_id = id;
    x.ps = ps;
    x.need = wait;
    x.ans = issue;
    x.stale = stale;
    // A guard-false lane was met at retire: a parked wait has it released at
    // once; a held one answers the warp whole.
    if (!held && x.resident && (issue & ~wait)) {
      answerTo(w, issue & ~wait, false);
      k_.hit("bar_wait_guard_false");
    }
    if (!wait) {
      x.waiting = false;
      if (held || !x.resident) answerTo(w, issue, held);
      return;
    }
    checkWait(w);
  }

  void work() override {
    const Ch &c = ch();
    if (has(c.rau_syu, 0)) {
      const Bits m = take(c.rau_syu, 0).payload;
      const unsigned op = unsigned(get(m, c.rau_syu, "syu_alloc_op"));
      const unsigned w = unsigned(get(m, c.rau_syu, "warp_id")) & 31;
      if (op == kSyuAlloc) {
        // A CTA admitted whole: its contexts, each with 32 live lanes but
        // the last warp, which has last_lanes + 1; its barriers at phase 0,
        // every live lane's rule.
        const uint32_t mask = uint32_t(get(m, c.rau_syu, "warp_mask"));
        const unsigned last = unsigned(get(m, c.rau_syu, "last_lanes")) + 1;
        const unsigned cta = unsigned(get(m, c.rau_syu, "cta_slot"));
        bar_[cta] = {};
        for (unsigned v = 0; v != 32; ++v) {
          if (!(mask >> v & 1u)) continue;
          ctx_[v] = Ctx();
          ctx_[v].valid = true;
          ctx_[v].cta = cta;
          ctx_[v].live = v == w && last < 32 && k_.brk != "bar-full-last" ? (1u << last) - 1 : ~0u;
        }
      } else if (op == kSyuFree) {
        const unsigned cta = unsigned(get(m, c.rau_syu, "cta_slot"));
        for (Ctx &x : ctx_)
          if (x.valid && x.cta == cta) x = Ctx();
        bar_.erase(cta);
      } else if (op == kSyuDemote) {
        // Not resident: a wait it has pending is answered to RAU when its
        // barrier lets it go; with none, RAU has it ready at once.
        Ctx &x = ctx_[w];
        x.resident = false;
        x.held = false;   // the rewind took OOE's hold back to the wait
        if (!x.waiting) answerTo(w, 0, false);
      } else {
        ctx_[w].resident = true;
        ctx_[w].waiting = false;   // the restored warp asks again
      }
    }
    if (has(c.ooe_syu, 0)) {
      const Receiver::Msg rm = take(c.ooe_syu, 0);
      const Bits &m = rm.payload;
      const unsigned w = unsigned(get(m, c.ooe_syu, "warp_id")) & 31;
      const unsigned kindv = unsigned(get(m, c.ooe_syu, "bar_kind"));
      const unsigned id = unsigned(get(m, c.ooe_syu, "barrier_id")) % kIds;
      const uint32_t issue = uint32_t(get(m, c.ooe_syu, "issue_mask"));
      const uint32_t guard = uint32_t(get(m, c.ooe_syu, "guard_mask"));
      const bool held = get(m, c.ooe_syu, "held") != 0;
      Ctx &x = ctx_[w];
      if (!x.valid) {
        k_.fail("syu: warp %u reports a barrier, and RAU allocated it no CTA", w);
      } else if (unsigned(get(m, c.ooe_syu, "cta_slot")) != x.cta) {
        k_.fail("syu: warp %u's report names CTA slot %u; RAU gave it %u", w,
                unsigned(get(m, c.ooe_syu, "cta_slot")), x.cta);
      } else if (kindv == kBarArriveK) {
        // Each arriving lane is one arrival, in ascending lane order (O-74):
        // under a count, the nth completes the phase and the rest are the
        // next phase's; under the every-live-lane rule a lane's second
        // arrival changes nothing.
        const uint32_t lanes = issue & guard;
        Bar &b = bar_[x.cta][id];
        k_.hit("bar_arrive");
        if (b.count) {
          for (unsigned l = 0; l != 32; ++l) {
            if (!(lanes >> l & 1u)) continue;
            x.pend[id] |= 1u << l;
            x.ever[id] |= 1u << l;
            if (++b.n >= b.count) {
              k_.hit("bar_count_complete");
              completePhase(w, id);
            }
          }
        } else {
          x.pend[id] |= lanes;
          x.ever[id] |= lanes;
          b.n += unsigned(__builtin_popcount(lanes));
          tryComplete(w, id);
        }
      } else if (kindv == kBarWaitK) {
        // bar.wait holds each waiting lane (issue & guard, OI-402) until the
        // phase it last arrived in completes; a lane that has not arrived
        // since its CTA started leaves at once (O-99, SA-23 (4)).
        // syu-wait-unarrived-parks: those lanes wait for a phase they never
        // joined, until id's next completion.
        const uint32_t wait = k_.brk == "syu-wait-ignores-guard" ? issue : issue & guard;
        const uint32_t unarr = wait & ~x.ever[id];
        if (unarr) k_.hit("bar_wait_unarrived");
        startWait(w, id, issue, wait, held, false, 0,
                  k_.brk == "syu-wait-unarrived-parks" ? unarr : 0);
      } else if (kindv == kBarWaitPhaseK) {
        // bar.wait.phase (O-27, O-74): each waiting lane holds until id's
        // phase parity equals its bit of phase_mask, its ps.
        const uint32_t wait = k_.brk == "syu-wait-ignores-guard" ? issue : issue & guard;
        k_.hit("bar_wait_phase");
        startWait(w, id, issue, wait, held, true, uint32_t(get(m, c.ooe_syu, "phase_mask")));
      } else if (kindv == kBarExitK) {
        // Its lanes are waited for no more: any barrier of the CTA under the
        // every-live-lane rule may now be complete. An exit counts for
        // nothing under a count.
        if (k_.brk != "bar-no-exit") x.live &= ~issue;
        for (unsigned i = 0; i != kIds; ++i)
          if (!bar_[x.cta][i].count) tryComplete(w, i);
      } else if (kindv == kBarInitK) {
        // bar.init #id, n applies at once (O-74): arrivals already made in
        // the open phase that meet n complete it now.
        Bar &b = bar_[x.cta][id];
        b.count = unsigned(get(m, c.ooe_syu, "phase_mask")) & ((1u << ccv::kWBarInitCount) - 1);
        k_.hit(b.count ? "bar_init_count" : "bar_init_default");
        tryComplete(w, id);
      } else if (kindv == kMonArmK) {
        // A monitor arm (serial 8): the SYU stub answers every mwait at once
        // (ISA section 5.12), so an arm changes nothing here.
        k_.hit("syu_mon_arm");
      } else if (kindv == kTimedWaitK || kindv == kMonWaitK) {
        // A timed or monitored wait's report (PF-63/64, O-97; TI-808: bar_kind
        // 4 nanowait, 5 mwait) is a hint the ISA lets end at once (section
        // 5.12). FET parks its issue lanes (F8, FI-16), so SYU answers them on
        // ccv_syu_fet_rel at once; OOE, if it holds the warp, is answered on
        // its own channel instead (OI-388, EI-12). SYU sets no deadline on
        // ccv_syu_cru_wait (SA's SYU batch).
        if (issue && k_.brk != "syu-wait-never-wakes") answerTo(w, issue, held);
        k_.hit(kindv == kTimedWaitK ? "syu_timed_wake" : "syu_mon_wake");
      } else {
        k_.fail("syu: warp %u's bar_kind %u, which the schema does not name", w, kindv);
      }
    }
    while (!out_.empty() && can(out_.front().chan, 0)) {
      send(out_.front().chan, 0, out_.front().msg, makeUid(IdClass::kNone, 0));
      out_.pop_front();
    }
  }
  bool busy() const override { return !out_.empty(); }
};

/// SPM (TI's rev 230; SPM spec rev 2, AR's rev 227): the scratchpad,
/// CCV_SPM_BYTES in CCV_SPM_BANKS banks of a word. Its resolver issues one
/// pass a cycle into the banks, so a memop's first pass answers
/// CCV_LAT_SPM_BASE cycles after it arrives and each further one a cycle
/// later, pipelined; a pass's response says how many cycles it waited for
/// the resolver (conflict_serialization). It reads and writes at its
/// arrival, which orders it as MIU sent it; MIU holds a load behind a store
/// to its words. spm-no-wait: every pass issues as it arrives.
///
/// Each bank is a ccv_common_rf_1r1w of 1024 x 32 (AR 371, DA rev 124): a
/// read port and a write port, each a word a cycle, and no byte enables. A
/// pass that writes a whole word of a bank writes it on the write port in
/// its own cycle. One that writes part of a word (a byte, a halfword, or a
/// lane mask that splits the word) reads the word on the read port in its
/// cycle and writes the merge on the write port the next (a
/// read-modify-write), so it holds that bank's read slot, which the
/// resolver gives no read that cycle, and the bank's write slot the next,
/// which it gives no write. A pass waits for every port it needs, counted in
/// its conflict_serialization as a bank conflict (spm_rmw_wait).
/// The ports each bank is given, cycle by cycle, are kept apart from the
/// resolver's books and checked: never two reads or two writes of one bank
/// in a cycle. spm-rmw-uncharged: the resolver books a read-modify-write as
/// a whole-word write (no read slot, its write in its own cycle), and the
/// port check catches the write its merge then shares a cycle with.
/// spm-rmw-no-merge: the merge drops the word's old bytes.
class Spm : public Stub {
public:
  Spm(int inst, Kernel &k) : Stub(inst, k), mem_(ccv::kSpmBytes) {}
  const char *kind() const override { return "spm"; }
private:
  static_assert(ccv::kSpmBanks <= 64, "a bank set is a 64-bit mask");
  std::vector<uint8_t> mem_;
  uint64_t next_ = 0;   ///< the first cycle the resolver is free
  struct Out { uint64_t at; unsigned slot; Bits msg; uint64_t tid; };
  std::deque<Out> out_;
  /// The resolver's books: the banks whose read and write ports a cycle's
  /// passes hold. And the ports each bank was given, the check's, apart.
  std::map<uint64_t, uint64_t> rd_, wr_, rd_used_, wr_used_;
  void use(std::map<uint64_t, uint64_t> &m, uint64_t at, uint64_t banks, const char *port) {
    if (!banks) return;
    uint64_t &u = m[at];
    if (u & banks) {
      const unsigned b = unsigned(__builtin_ctzll(u & banks));
      k_.fail("spm: bank %u's %s port given twice in cycle %llu (a ccv_common_rf_1r1w has one; AR 371)",
              b, port, (unsigned long long)at);
    }
    u |= banks;
  }
  static uint64_t at(const std::map<uint64_t, uint64_t> &m, uint64_t c) {
    auto it = m.find(c);
    return it == m.end() ? 0 : it->second;
  }
  /// Zeroing (WA-4, WA-8, AR 468, AR 470 (13), AR 480 (6); task 118): RAU's
  /// regions on ccv_rau_spm_zero, in arrival order, a 128-byte row (every
  /// bank's word) at a time, on a cycle no pass has booked a bank's write
  /// port and none arrives, but at least one row in every 8 cycles: a row
  /// taken under that floor goes at the first cycle no pass has booked and
  /// delays the passes that come after it, never one booked before it.
  /// Each region's done on ccv_spm_rau_zero_done, in send order. A kill ack
  /// never waits for zeroing (killQuiet). spm-zero-order: the newest region
  /// is zeroed first, so its done overtakes an older one's, which RAU must
  /// refuse (WA-27 (7)).
  struct Zero { uint64_t base, limit, row; };
  std::deque<Zero> zops_;
  std::deque<uint64_t> zdone_;
  unsigned zskip_ = 0;   ///< cycles since the last zero row, with a region queued
  void zero(bool pass_now) {
    const Ch &c = ch();
    while (has(c.rau_spm_zero, 0)) {
      const Bits m = take(c.rau_spm_zero, 0).payload;
      const uint64_t b = get(m, c.rau_spm_zero, "spm_base"), l = get(m, c.rau_spm_zero, "spm_limit");
      if (b % kLine || (l + 1) % kLine || l < b || l >= ccv::kSpmBytes)
        k_.fail("spm: a zero of bytes %llx to %llx, not whole rows of SPM",
                (unsigned long long)b, (unsigned long long)l);
      else if (k_.brk == "spm-zero-order")
        zops_.push_front({b, l, b / kLine});
      else
        zops_.push_back({b, l, b / kLine});
    }
    if (!zops_.empty()) {
      const uint64_t all = ccv::kSpmBanks == 64 ? ~0ull : (1ull << ccv::kSpmBanks) - 1;
      uint64_t at_c = now_;
      bool go = !pass_now && !(at(wr_, now_) & all);
      if (!go && zskip_ + 1 >= 8) {          // the floor: one row in 8 cycles
        while (at(wr_, at_c) & all) ++at_c;
        go = true;
      }
      if (go) {
        Zero &z = zops_.front();
        wr_[at_c] |= all;
        use(wr_used_, at_c, all, "write");
        std::fill(mem_.begin() + z.row * kLine, mem_.begin() + (z.row + 1) * kLine, 0);
        zskip_ = 0;
        if (++z.row * kLine > z.limit) {
          zdone_.push_back(z.base);
          zops_.pop_front();
        }
      } else {
        ++zskip_;
      }
    }
    if (!zdone_.empty() && can(c.spm_zero_done, 0)) {
      Bits r = msgOf(c.spm_zero_done);
      put(r, c.spm_zero_done, "spm_base", zdone_.front());
      send(c.spm_zero_done, 0, r, makeUid(IdClass::kNone, 0));
      zdone_.pop_front();
    }
  }
  void work() override {
    const Ch &c = ch();
    {
      bool pass_now = false;
      for (unsigned s = 0; s != kChans[c.miu_spm].rate; ++s) pass_now = pass_now || has(c.miu_spm, s);
      zero(pass_now);
    }
    for (unsigned s = 0; s != kChans[c.miu_spm].rate; ++s)
      while (has(c.miu_spm, s)) {
        Receiver::Msg m = take(c.miu_spm, s);
        const uint32_t alsb = field(c.miu_spm, "bank_addr").lsb;
        const uint32_t mlsb = field(c.miu_spm, "byte_mask").lsb;
        const bool wr = get(m.payload, c.miu_spm, "spm_op") == kSpmWrite;
        const Line wd = getLine(m.payload, field(c.miu_spm, "write_data").lsb);
        Line rd{};
        // The banks the pass reads, writes whole, and reads-modifies-writes.
        uint64_t rdb = 0, whole = 0, rmw = 0;
        for (unsigned b = 0; b != ccv::kSpmBanks; ++b) {
          const uint64_t w = m.payload.get(alsb + ccv::kWSpmWord * b, ccv::kWSpmWord);
          const uint64_t a = (w * ccv::kSpmBanks + b) * 4;
          const unsigned bm = unsigned(m.payload.get(mlsb + 4 * b, 4));
          if (!bm) continue;
          if (!wr) {
            rdb |= uint64_t(1) << b;
            for (unsigned k = 0; k != 4; ++k)
              if (bm >> k & 1u) rd[4 * b + k] = mem_[a + k];
          } else if (bm == 0xF) {
            whole |= uint64_t(1) << b;
            for (unsigned k = 0; k != 4; ++k) mem_[a + k] = wd[4 * b + k];
          } else {
            // Read the word, merge the enabled bytes into it, write it all.
            rmw |= uint64_t(1) << b;
            for (unsigned k = 0; k != 4; ++k) {
              const uint8_t old = k_.brk == "spm-rmw-no-merge" ? 0 : mem_[a + k];
              mem_[a + k] = bm >> k & 1u ? wd[4 * b + k] : old;
            }
          }
        }
        if (rmw) k_.hit("spm_rmw");
        // What the resolver books: the read slot and the next cycle's
        // write for a read-modify-write (spm-rmw-uncharged: a whole write).
        const bool unch = k_.brk == "spm-rmw-uncharged";
        const uint64_t brd = rdb | (unch ? 0 : rmw), bwr = whole | (unch ? rmw : 0),
                       bwr1 = unch ? 0 : rmw;
        uint64_t start = k_.brk == "spm-no-wait" ? now_ : std::max(now_, next_);
        if (k_.brk != "spm-no-wait")
          while ((at(rd_, start) & brd) || (at(wr_, start) & bwr) || (at(wr_, start + 1) & bwr1)) {
            ++start;
            k_.hit("spm_rmw_wait");
          }
        rd_[start] |= brd;
        wr_[start] |= bwr;
        if (bwr1) wr_[start + 1] |= bwr1;
        // The ports the banks are given: a merge's write is the next cycle's.
        use(rd_used_, start, rdb | rmw, "read");
        use(wr_used_, start, whole, "write");
        use(wr_used_, start + 1, rmw, "write");
        next_ = start + 1;
        Bits r = msgOf(c.spm_miu);
        put(r, c.spm_miu, "req_id", get(m.payload, c.miu_spm, "req_id"));
        putLine(r, field(c.spm_miu, "read_data").lsb, rd);
        const uint64_t cap = (uint64_t(1) << ccv::kWConflictSer) - 1;
        // A write is answered only once it is in its bank (MA-58, AR 478):
        // a read-modify-write's merge writes the cycle after its read, so
        // its answer comes a cycle later, counted in conflict_serialization.
        const uint64_t late = rmw ? 1 : 0;
        put(r, c.spm_miu, "conflict_serialization", std::min(start - now_ + late, cap));
        out_.push_back({start + late + ccv::prov::kLatSpmBase, s, r, m.tid});
      }
    for (auto *mp : {&rd_, &wr_, &rd_used_, &wr_used_})
      while (!mp->empty() && mp->begin()->first + 1 < now_) mp->erase(mp->begin());
    for (auto it = out_.begin(); it != out_.end();)
      if (it->at <= now_ && can(c.spm_miu, it->slot)) {
        send(c.spm_miu, it->slot, it->msg, it->tid);
        it = out_.erase(it);
      } else {
        ++it;
      }
  }
  bool busy() const override { return !out_.empty() || !zops_.empty() || !zdone_.empty(); }
  /// SPM's kill ack never waits for zeroing (WA-8): the region is RAU's.
  bool killQuiet(uint32_t) const override { return out_.empty(); }
};

/// Any block with nothing on a kernel's path yet.
class Idle : public Stub {
public:
  Idle(int inst, Kernel &k, const char *n) : Stub(inst, k), n_(n) {}
  const char *kind() const override { return n_; }
private:
  void work() override {}
  const char *n_;
};

} // namespace

// Declared in stub.h (FET F15 (17), DEC D12 (18)); outside the anonymous
// namespace so the DEC model links to it (EI re:TI-867).
bool wrongPathRefused(uint64_t tid, uint64_t word) {
  if (uidClass(tid) != IdClass::kWrong) return false;
  const OpEnc *e = encOfWord(word);
  return e && !wrongPathRow(&kOps[e->opcode - 1]);
}

/// The RCU model (sim/rcu/rcu_block.cpp; RI-2, RA-38), and the stub here
/// beside it, in both hosts. The model is the default since RI's M0 (RI-8,
/// RA's acceptance at its rev 68); CCV_RCU_IMPL=stub selects the stub.
std::unique_ptr<Block> makeRcuModel(int inst, Kernel &k);

static std::unique_ptr<Block> makeRcu(int inst, Kernel &k) {
  const char *impl = std::getenv("CCV_RCU_IMPL");
  if (impl && std::string(impl) == "stub") return std::make_unique<Rcu>(inst, k);
  return makeRcuModel(inst, k);
}

/// MA's Phase 1 DCU resource model (sim/dcu/dcu_p1.cpp; MA-21, DA rev 125):
/// the stub's function with the banks' timing, for Phase 1's sweeps.
/// CCV_DCU_IMPL=p1 selects it; the stub stays the default and the reference.
/// DI's DCU model (sim/dcu/dcu_block.cpp, dcu_core.cpp; DI-1): CCV_DCU_IMPL=model.
std::unique_ptr<Block> makeDcuP1(int inst, Kernel &k);
std::unique_ptr<Block> makeDcuModel(int inst, Kernel &k);

static std::unique_ptr<Block> makeDcu(int inst, Kernel &k) {
  const char *impl = std::getenv("CCV_DCU_IMPL");
  if (impl && std::string(impl) == "p1") return makeDcuP1(inst, k);
  if (impl && std::string(impl) == "model") return makeDcuModel(inst, k);
  return std::make_unique<Dcu>(inst, k);
}

/// MI's MIU model (sim/miu/miu_block.cpp; MI-1): the default in both hosts
/// since M0 (DA, MA-75: the makeMiu flip); CCV_MIU_IMPL=stub selects the stub.
std::unique_ptr<Block> makeMiuModel(int inst, Kernel &k);

static std::unique_ptr<Block> makeMiu(int inst, Kernel &k) {
  const char *impl = std::getenv("CCV_MIU_IMPL");
  if (impl && std::string(impl) == "stub") return std::make_unique<Miu>(inst, k);
  return makeMiuModel(inst, k);
}

/// WI's RAU model (sim/rau/; WI-1, task 118): CCV_RAU_IMPL=model selects it,
/// CCV_RAU_IMPL=stub (the default) the stub, until the model passes M0. No
/// sim/rau/ file is in blocks.list yet, so the symbol is weak: with none
/// linked, =model stops the run rather than run the stub in its place.
std::unique_ptr<Block> makeRauModel(int inst, Kernel &k) __attribute__((weak));

static std::unique_ptr<Block> makeRau(int inst, Kernel &k) {
  const char *impl = std::getenv("CCV_RAU_IMPL");
  const std::string v = impl ? impl : "";
  if (v == "model") {
    if (!makeRauModel) {
      std::fprintf(stderr, "CCV_RAU_IMPL=model: no RAU model is linked into this build "
                           "(sim/rau/ is not in sim/skel/blocks.list yet)\n");
      std::abort();
    }
    return makeRauModel(inst, k);
  }
  if (!v.empty() && v != "stub") {
    std::fprintf(stderr, "CCV_RAU_IMPL=%s: not stub or model\n", v.c_str());
    std::abort();
  }
  return std::make_unique<Rau>(inst, k);
}

/// FI's FET model (sim/fet/; FI-7 (3)) and EI's DEC model (sim/dec/; EI-7):
/// CCV_FET_IMPL and CCV_DEC_IMPL select model or stub (the default), as
/// CCV_RAU_IMPL does, until each passes M0. Weak until each block's files are
/// in blocks.list (its implementer appends them): with none linked, =model
/// stops the run rather than run the stub in its place.
std::unique_ptr<Block> makeFetModel(int inst, Kernel &k) __attribute__((weak));
std::unique_ptr<Block> makeDecModel(int inst, Kernel &k) __attribute__((weak));
/// SI's SYU model (sim/syu/; SA-28, TI-862): CCV_SYU_IMPL selects model or
/// stub (the default) the same way, until it passes M0; weak until SI appends
/// its files to blocks.list.
std::unique_ptr<Block> makeSyuModel(int inst, Kernel &k) __attribute__((weak));

template <class StubT>
static std::unique_ptr<Block> makeImpl(const char *var, const char *dir,
                                       std::unique_ptr<Block> (*model)(int, Kernel &),
                                       int inst, Kernel &k) {
  const char *impl = std::getenv(var);
  const std::string v = impl ? impl : "";
  if (v == "model") {
    if (!model) {
      std::fprintf(stderr, "%s=model: no model is linked into this build "
                           "(%s is not in sim/skel/blocks.list yet)\n", var, dir);
      std::abort();
    }
    return model(inst, k);
  }
  if (!v.empty() && v != "stub") {
    std::fprintf(stderr, "%s=%s: not stub or model\n", var, v.c_str());
    std::abort();
  }
  return std::make_unique<StubT>(inst, k);
}

/// PI's PCA model (sim/pca/; PI-1, TI-749) is the default since it passed M0
/// (PI-13, TI-774) and the skeleton's Sender honours COMB at rcu_pca_mig@rcu
/// (RI-104); CCV_PCA_IMPL=stub selects the stub.
std::unique_ptr<Block> makePcaModel(int inst, Kernel &k);

static std::unique_ptr<Block> makePca(int inst, Kernel &k) {
  const char *impl = std::getenv("CCV_PCA_IMPL");
  const std::string v = impl ? impl : "";
  if (v == "stub") return std::make_unique<Pca>(inst, k);
  if (!v.empty() && v != "model") {
    std::fprintf(stderr, "CCV_PCA_IMPL=%s: not stub or model\n", v.c_str());
    std::abort();
  }
  return makePcaModel(inst, k);
}

std::unique_ptr<Block> makeKernelBlock(int inst, Kernel &k) {
  if (inst < 0) return std::make_unique<Testbench>(inst, k);
  switch (kBlkInsts[inst].type) {
  case Blk::FET:  return makeImpl<Fet>("CCV_FET_IMPL", "sim/fet/", makeFetModel, inst, k);
  case Blk::DEC:  return makeImpl<Dec>("CCV_DEC_IMPL", "sim/dec/", makeDecModel, inst, k);
  case Blk::OOE:  return makeOoe(inst, k);          // ooe.cpp
  case Blk::RCU:  return makeRcu(inst, k);          // CCV_RCU_IMPL
  case Blk::LANE: return std::make_unique<Lane>(inst, k);
  case Blk::MIU:  return makeMiu(inst, k);          // CCV_MIU_IMPL
  case Blk::DCU:  return makeDcu(inst, k);          // CCV_DCU_IMPL
  case Blk::MLC:  return std::make_unique<Mlc>(inst, k);
  case Blk::EXB:  return std::make_unique<Exb>(inst, k);
  case Blk::RAU:  return makeRau(inst, k);          // CCV_RAU_IMPL
  case Blk::PCA:  return makePca(inst, k);          // CCV_PCA_IMPL
  case Blk::CRU:  return std::make_unique<Cru>(inst, k);
  case Blk::SYU:  return makeImpl<Syu>("CCV_SYU_IMPL", "sim/syu/", makeSyuModel, inst, k);
  case Blk::SPM:  return std::make_unique<Spm>(inst, k);
  default:
    return std::make_unique<Idle>(inst, k, blkName(kBlkInsts[inst].type));
  }
}

KernelReport compareFinal(Kernel &k) {
  k.flushHeld();
  KernelReport r;
  // How many of each warp's instructions retired, in order.
  std::vector<uint32_t> nret(k.orcs.size(), 0);
  for (uint64_t s : k.retire_order)
    if (seqWarp(uint32_t(s)) < nret.size()) ++nret[seqWarp(uint32_t(s))];
  auto isParked = [&](unsigned w) { return k.parkedNow(w); };
  // Each warp's registers against its own run of ccv-sim.
  // A warp the kill ended mid-run (V-24) has no final state to compare: it
  // is held only to its retire order, a prefix of ccv-sim's, below. A
  // faulted warp is compared as its fault left it.
  // A warp the machine check killed (AR 370), its record F-MACHINE, is cut
  // short too, whatever ccv-sim's run of it went on to do.
  // A warp a host kill took (CCV_CRU_SCRIPT, WI-32) likewise, whatever its
  // run went on to do, unless it had faulted first.
  auto cut = [&](unsigned w) { return k.killed.count(w) && (!k.orcs[w].faults || k.cutShort(w)); };
  // The kill (V-24): every owner acked it at its epoch, and every warp that
  // faulted was killed.
  if (k.kill_unacked) {
    std::string who;
    for (const FabDesc &f : kFabs)
      if (!std::strcmp(f.name, "kill_ack"))
        for (unsigned i = 0; i != f.nblks; ++i)
          if (k.kill_unacked >> i & 1u) who += std::string(who.empty() ? "" : " ") + blkName(f.blks[i]);
    k.fail("rau: the kill never completed: no ack at its epoch from %s", who.c_str());
  }
  for (const auto &f : k.faults)
    if (!k.killed.count(f.first)) k.fail("rau: warp %u faulted and was never killed", f.first);
  // A core-fatal UE ends the core (AR 370 (4)): CRU took the machine check,
  // and its kill took every warp that had not exited (the loop above holds
  // each F-MACHINE record to a kill).
  if (k.mce_raised && !k.mce_taken)
    k.fail("cru: DCU raised a core-fatal UE on ccv_dcu_cru_err, and CRU never took the "
           "machine check");
  // Every warp the machine check killed has its record; a warp that had
  // exited before it has none and needs none, and one with a record but no
  // kill is caught above.
  if (k.mce_taken)
    for (unsigned w : k.killed)
      if (!k.faults.count(w))
        k.fail("cru: warp %u ended in the machine check with no record (F-MACHINE)", w);
  for (unsigned w = 0; w != k.orcs.size(); ++w) {
    if (isParked(w) || cut(w)) continue;
    const Oracle &o = k.orcs[w];
    // A partial oracle (PARTIAL=1) has no final state to compare: the run
    // must stop short of its last record, so a warp that exits fails.
    if (o.partial) {
      if (k.finals.count(w))
        k.fail("kernel: warp %u exited, but its oracle is partial: ccv-sim stopped at MAXSTEPS", w);
      continue;
    }
    // A run ccv-sim ended in a fault must end in CRU's fault too (TI-26);
    // CRU's stub held its fields to ccv-sim's as it took it.
    if (o.faults && !k.faults.count(w))
      k.fail("cru: warp %u never faulted; ccv-sim ended it with %s at pc %llx", w,
             o.fault.cause.c_str(), (unsigned long long)o.fault.pc);
    // A warp that never exited is read through the maps of the context it
    // last ran in (WI-26 (1)); with the RAU stub, its own.
    const unsigned cx = k.ctxOf(w);
    const std::vector<unsigned> &rat = k.ratOf(cx);
    const char *who = k.orcs.size() == 1 ? "" : "warp ";
    const std::string wn = k.orcs.size() == 1 ? "" : std::to_string(w) + " ";
    // As it exited, if RAU saw it exit; else the registers as they are now.
    auto fin = k.finals.find(w);
    for (unsigned a = 0; a != kArchGprs; ++a)
      for (unsigned l = 0; l != kLanes; ++l) {
        // Within the register's final width: ccv-sim keeps the bits above
        // a narrow element as the slice last held them (AR-24).
        const uint32_t em = elemMask(o.final_widths >> 2 * a & 3u);
        const uint32_t got = fin != k.finals.end() ? fin->second.gpr[a][l] : k.gprAt(rat[a], l);
        if ((got & em) != (o.final_gpr[a][l] & em)) {
          if (r.gpr_mismatch++ < 4)
            std::fprintf(stderr, "FINAL %s%sR%u lane %u: machine %08x, ccv-sim %08x\n", who,
                         wn.c_str(), a, l, got & em, o.final_gpr[a][l] & em);
        }
      }
    std::vector<unsigned> pmap = cx < k.prat.size() ? k.prat[cx] : std::vector<unsigned>();
    if (pmap.empty())
      for (unsigned p = 0; p != kArchPreds; ++p) pmap.push_back(physPred(cx, p));
    if (k.brk == "swap-prat0" && w == 0) std::swap(pmap[0], pmap[1]);
    for (unsigned p = 0; p != kArchPreds; ++p) {
      const uint32_t got = fin != k.finals.end() ? fin->second.pred[p] : k.predAt(pmap[p]);
      if (got != o.final_pred[p]) {
        ++r.pred_mismatch;
        std::fprintf(stderr, "FINAL %s%sP%u: machine %08x, ccv-sim %08x\n", who, wn.c_str(), p,
                     got, o.final_pred[p]);
      }
    }
  }
  // A machine-checked core (AR 370) ends mid-run with no defined memory:
  // the host resets it. Its warps were held to their retire order above.
  if (!k.mce_taken) {
  // Memory: what each warp's run left changed from the memory they all began
  // with, together. Each CTA must write words of its own: two runs leaving
  // one word differently is a kernel that races, refused as a mismatch.
  std::map<uint64_t, uint32_t> init, want;
  for (auto &w : k.orcs[0].init_mem) init[w.first] = w.second;
  // A parked warp never ran past its boundary, so its run's final memory is
  // not what the machine holds: it is left out (no parked kernel stores).
  // A warp a host kill took (WI-32) ran a prefix of its run: its final
  // memory is left out, and each byte a store of that prefix wrote may hold
  // the value it began with or any value one of those stores wrote.
  auto hostCut = [&](unsigned w) { return k.host_kill && cut(w); };
  std::map<uint64_t, std::set<uint8_t>> prefix;
  for (unsigned ow = 0; ow != k.orcs.size(); ++ow)
    if (hostCut(ow))
      for (uint32_t i = 0; i != nret[ow] && i < k.orcs[ow].recs.size(); ++i)
        for (const MemAcc &m : k.orcs[ow].recs[i].mem)
          if (m.write && !m.shared)
            for (unsigned b = 0; b != m.bytes && b != 4; ++b)
              // The control: the prefix's stores accepted as never made.
              if (k.brk == "host-kill-no-prefix") prefix[m.addr + b];
              else prefix[m.addr + b].insert(uint8_t(m.val >> 8 * b));
  auto byteAt = [&](uint64_t a) -> uint8_t {
    const uint64_t line = a / 128 * 128;
    auto d = k.dcu_dirty.find(line);
    auto it = k.mem.find(a);
    return d != k.dcu_dirty.end() ? d->second[a - line] : it == k.mem.end() ? 0 : it->second;
  };
  auto initByte = [&](uint64_t a) -> uint8_t {
    auto i = init.find(a & ~uint64_t(3));
    return i == init.end() ? 0 : uint8_t(i->second >> 8 * (a & 3));
  };
  // Whether byte a may hold v by a host-killed warp's prefix.
  auto prefixOk = [&](uint64_t a, uint8_t v) {
    auto p = prefix.find(a);
    return p != prefix.end() && (p->second.count(v) || v == initByte(a));
  };
  for (unsigned ow = 0; ow != k.orcs.size(); ++ow)
    for (auto &w : isParked(ow) || hostCut(ow) ? std::vector<std::pair<uint64_t, uint32_t>>()
                                               : k.orcs[ow].final_mem) {
      auto i = init.find(w.first);
      const bool changed = i == init.end() ? w.second != 0 : i->second != w.second;
      if (!changed && !want.count(w.first)) { want[w.first] = w.second; continue; }
      if (!changed) continue;
      auto o2 = want.find(w.first);
      const bool other = o2 != want.end() &&
                         o2->second != (i == init.end() ? 0u : i->second) && o2->second != w.second;
      if (other && r.mem_mismatch++ < 4)
        std::fprintf(stderr, "FINAL [%llx]: two warps' runs leave it %08x and %08x\n",
                     (unsigned long long)w.first, o2->second, w.second);
      want[w.first] = w.second;
    }
  for (auto &w : want) {
    uint32_t v = 0;
    bool ok = true;
    for (unsigned b = 0; b != 4; ++b) {
      // Through DCU's dirty lines first: write-back keeps them there.
      const uint8_t mb = byteAt(w.first + b);
      v |= uint32_t(mb) << (8 * b);
      if (mb != uint8_t(w.second >> 8 * b) && !prefixOk(w.first + b, mb)) ok = false;
    }
    if (!ok && r.mem_mismatch++ < 4)
      std::fprintf(stderr, "FINAL [%llx]: machine %08x, ccv-sim %08x\n",
                   (unsigned long long)w.first, v, w.second);
  }
  // A byte only a host-killed warp's prefix wrote: its start or one of those.
  for (const auto &p : prefix) {
    if (want.count(p.first & ~uint64_t(3))) continue;
    const uint8_t mb = byteAt(p.first);
    if (!prefixOk(p.first, mb) && r.mem_mismatch++ < 4)
      std::fprintf(stderr, "FINAL [%llx]: machine byte %02x, which no store of a host-killed "
                   "warp's retired prefix wrote and it did not begin as\n",
                   (unsigned long long)p.first, mb);
  }
  }
  // Each warp retires its own instructions in its own order.
  unsigned groups = 0;
  // A faulting instruction counts in ccv-sim's issue groups and never retires.
  for (unsigned w = 0; w != k.orcs.size(); ++w)
    groups += isParked(w) || cut(w) ? nret[w] : k.orcs[w].issue_groups - (k.orcs[w].faults ? 1 : 0);
  bool whole = k.retired == groups;
  std::vector<uint32_t> next(k.orcs.size(), 0);
  for (uint64_t s : k.retire_order) {
    const unsigned w = seqWarp(uint32_t(s));
    whole = whole && w < next.size() && seqIndex(uint32_t(s)) == next[w]++;
  }
  // Per lane (TI-881 (a), FET F15 (19)): each lane retires its own records,
  // in their order. A stub FET follows ccv-sim's groups, so the order of the
  // records as wholes holds as well; FET's model picks its own groups, and
  // the lanes alone are held, each to every record it ran.
  bool per_lane = true;
  std::map<unsigned, std::array<uint32_t, kLanes>> rpos;
  for (uint64_t s : k.retire_order) {
    const unsigned w = seqWarp(uint32_t(s));
    if (w >= k.orcs.size()) { per_lane = false; continue; }
    const Kernel::LaneCursor &c = k.laneCursor(w);
    auto &rp = rpos.try_emplace(w).first->second;
    auto step = [&](unsigned l, int64_t ri) {
      per_lane = per_lane && ri >= 0 && rp[l] < c.recs[l].size() && c.recs[l][rp[l]] == uint64_t(ri);
      ++rp[l];
    };
    if (const Kernel::LaneUop *u = k.laneUop(uint32_t(s))) {
      for (unsigned l = 0; l != kLanes; ++l)
        if (u->mask >> l & 1u) step(l, u->ridx[l]);
    } else if (seqIndex(uint32_t(s)) < k.orcs[w].recs.size()) {
      const uint32_t i = seqIndex(uint32_t(s));
      for (unsigned l = 0; l != kLanes; ++l)
        if (k.orcs[w].recs[i].mask >> l & 1u) step(l, i);
    } else {
      per_lane = false;
    }
  }
  if (k.lane_ids)
    for (unsigned w = 0; w != k.orcs.size(); ++w) {
      if (isParked(w) || cut(w)) continue;
      const Kernel::LaneCursor &c = k.laneCursor(w);
      const auto &recs = k.orcs[w].recs;
      auto &rp = rpos.try_emplace(w).first->second;
      for (unsigned l = 0; l != kLanes; ++l) {
        const bool f = k.orcs[w].faults && !recs.empty() && recs.back().mask >> l & 1u;
        per_lane = per_lane && rp[l] + (f ? 1u : 0u) == c.recs[l].size();
      }
    }
  r.order_ok = per_lane && (k.lane_ids || whole);
  for (unsigned c = 0; c != kNumChans; ++c) {
    if (k.rx_per_chan[c]) ++r.channels_used;
    else r.unused += std::string(r.unused.empty() ? "" : " ") + kChans[c].name;
  }
  return r;
}

std::vector<unsigned> &Kernel::ratOf(unsigned w) {
  if (rat.size() <= w) rat.resize(w + 1);
  if (rat[w].empty()) rat[w].assign(kArchGprs, ccv::prov::kPhysZero);
  return rat[w];
}

std::vector<unsigned> &Kernel::pratOf(unsigned w, bool preds) {
  if (prat.size() <= w) prat.resize(w + 1);
  if (preds && prat[w].empty()) prat[w].assign(kArchPreds, ccv::prov::kPredZero);
  return prat[w];
}

std::string Kernel::loadOracles(const std::string &path) {
  orcs.assign(1, Oracle());
  if (std::string e = orcs[0].load(path); !e.empty()) return e;
  // A record's identity is its index below kLaneSeqBase, where FET's lane
  // uops' begin (task 64).
  if (orcs[0].recs.size() >= kLaneSeqBase)
    return path + ": " + std::to_string(orcs[0].recs.size()) + " records; an identity holds " +
           std::to_string(kLaneSeqBase);
  // The launch entry, from the file gen-oracle writes beside the records:
  // every warp of the kernel starts there.
  {
    const size_t sl = path.rfind('/');
    std::ifstream ef((sl == std::string::npos ? std::string(".") : path.substr(0, sl)) + "/entry");
    std::string t;
    if (ef >> t) orcs[0].entry = std::strtoull(t.c_str(), nullptr, 0);
  }
  // The warm boundary likewise, for FET's _warm bins (TI-983): a block
  // reads it from k_.orcs[0].warm_pc, never from the oracle's directory.
  {
    const size_t sl = path.rfind('/');
    std::ifstream wf((sl == std::string::npos ? std::string(".") : path.substr(0, sl)) + "/warm_pc");
    std::string t;
    if (wf >> t) orcs[0].warm_pc = std::strtoull(t.c_str(), nullptr, 0);
  }
  // The CTA's .shared bytes (launch.txt's, rounded to 128), likewise: the
  // launch description CRU's grid descriptor carries (task 118).
  {
    const size_t sl = path.rfind('/');
    std::ifstream sf((sl == std::string::npos ? std::string(".") : path.substr(0, sl)) + "/shared");
    std::string t;
    shared_bytes = sf >> t ? std::strtoull(t.c_str(), nullptr, 0) : 0;
  }
  // Its barriers (launch.txt's, gen-oracle's barriers file; WA-25 (8),
  // TI-691 (9)), which ccv-sim bounded the CTA's ids to: the descriptor's
  // barrier_count. None given, the default run of 1 << CCV_W_BAR_ID.
  {
    const size_t sl = path.rfind('/');
    std::ifstream bf((sl == std::string::npos ? std::string(".") : path.substr(0, sl)) + "/barriers");
    std::string t;
    barriers = bf >> t ? unsigned(std::strtoul(t.c_str(), nullptr, 0)) : 1u << ccv::kWBarId;
    std::ifstream be((sl == std::string::npos ? std::string(".") : path.substr(0, sl)) + "/barriers_end");
    uint64_t cta, id, ep;
    have_bar_end = bool(be);
    while (be >> cta >> id >> ep) bar_end[{uint32_t(cta), unsigned(id)}] = ep;
  }
  // The OOE model's settings a kernel runs under (kernel.cfg's OOE_CONFIG,
  // which gen-oracle writes beside the records: narrowadd's full_rows, AR-24's
  // interim). An explicit CCV_OOE_CONFIG follows it and so wins. Read here,
  // before either host builds its blocks.
  {
    const size_t sl = path.rfind('/');
    std::ifstream cf((sl == std::string::npos ? std::string(".") : path.substr(0, sl)) + "/ooe_config");
    std::string t;
    if (cf >> t) {
      const char *cur = std::getenv("CCV_OOE_CONFIG");
      const std::string v = cur && *cur ? t + "," + cur : t;
      setenv("CCV_OOE_CONFIG", v.c_str(), 1);
    }
  }
  // The declared credit exemptions (credit_exempt; AR 436, TI-619): in
  // force when OOE's knob is on, a3_credit_free=1 in CCV_OOE_CONFIG (the
  // last setting wins, as OOE's own parse takes it), or CCV_CREDIT_EXEMPT=1,
  // which puts them in force for an OOE without the knob.
  {
    bool on = false;
    if (const char *e = std::getenv("CCV_CREDIT_EXEMPT")) on = std::string(e) == "1";
    if (const char *cfg = std::getenv("CCV_OOE_CONFIG")) {
      std::string v = std::string(",") + cfg;
      for (size_t p = v.find(",a3_credit_free="); p != std::string::npos;
           p = v.find(",a3_credit_free=", p + 1))
        on = v.compare(p + 16, 1, "0") != 0 && v.size() > p + 16;
    }
    credit_exempt = on;
  }
  // Each run stands for one warp, which RAU gives warp_id w, its hardware
  // context: srd #2's %lanectx names it (O-64), so the run must have named
  // the same context (gen-oracle passes ccv-sim -context w; TI-35).
  auto ctx = [](const Oracle &o, unsigned w, const std::string &p) -> std::string {
    return o.lane_context != w
               ? p + ": ccv-sim ran it as context " + std::to_string(o.lane_context) +
                     ", but RAU gives it warp_id " + std::to_string(w)
               : "";
  };
  if (std::string e = ctx(orcs[0], 0, path); !e.empty()) return e;
  const std::string base =
      path.size() > 6 && path.compare(path.size() - 6, 6, ".jsonl") == 0
          ? path.substr(0, path.size() - 6) : path;
  for (unsigned w = 1;; ++w) {
    const std::string p = base + "." + std::to_string(w) + ".jsonl";
    if (FILE *f = std::fopen(p.c_str(), "r")) std::fclose(f);
    else break;
    Oracle o;
    if (std::string e = o.load(p); !e.empty()) return e;
    if (o.code != orcs[0].code || o.code_base != orcs[0].code_base || o.init_mem != orcs[0].init_mem)
      return p + ": not the code and memory warp 0 ran";
    if (std::string e = ctx(o, w, p); !e.empty()) return e;
    orcs.push_back(std::move(o));
  }
  // The runs' CTAs: the warps of one ccv-sim -cta run share its ctaid and
  // are one CTA (CP-30); each CTAS run is a CTA of its own. RAU admits a
  // CTA whole, a CTA slot and a context a warp, and reuses both as CTAs
  // finish (WA-26 (4)), so a grid may hold any number of CTAs, but no CTA
  // more warps than there are contexts.
  std::map<unsigned, unsigned> slot, warps;
  cta_of.clear();
  for (const Oracle &o : orcs) {
    cta_of.push_back(slot.emplace(o.ctaid, unsigned(slot.size())).first->second);
    if (++warps[o.ctaid] > ccv::kWarpContexts)
      return path + ": a CTA of more warps than CCV_WARP_CONTEXTS, which RAU can never admit";
  }
  ctas = unsigned(slot.size());
  return "";
}

std::string kernelName(const std::string &path) {
  const size_t sl = path.find_last_of('/');
  const std::string dir = sl == std::string::npos ? "." : path.substr(0, sl);
  const size_t s2 = dir.find_last_of('/');
  return s2 == std::string::npos ? dir : dir.substr(s2 + 1);
}

bool KernelEnd::after(uint64_t c, Kernel &k, Machine &m) {
  // A grouping-dependent result (TI-881 (d)): the run stops where it is.
  if (k.group_stop) return true;
  // A no_stall channel's receiver never stalls (WA-40): count what the
  // sender sees, per slot; printKernelReport fails each slot that saw one.
  if (nostall.empty()) nostall.assign(kNumSlots, 0);
  for (unsigned s = 0; s != kNumSlots; ++s)
    if (kChanNoStall[m.chanInstOf(s).chan] && m.tx(s).stalled()) ++nostall[s];
  bool in_flight = false;
  for (unsigned s = 0; s != kNumSlots && !in_flight; ++s)
    in_flight = m.tx(s).sent() != m.rx(s).received();
  // A machine-checked core may end with MIU still holding a store whose
  // merge read DCU withheld (AR 389: RAU waits for no ack from MIU on that
  // kill): nothing is in flight, and the host resets the core.
  if (c >= kReset && k.exited() && (k.busy == 0 || k.mce_done) && !in_flight) {
    if (!finished) finish = c;
    finished = true;
    ++quiet;
  } else {
    quiet = 0;
    finished = false;
  }
  k.busy = 0;
  return quiet == kTail;
}

void Kernel::barCompleted(unsigned hw, unsigned id) {
  if (brk == "syu-bar-uncounted") return;
  // SYU may complete an exited warp's queued arrive after RAU's free has
  // unbound its context (SI-27: an exited warp's arrive still counts), so an
  // unbound context resolves through its last oracle, which the free keeps
  // (ctx_last_); with none, orcIdx says so (WI-26).
  unsigned o;
  if (auto b = ctx_orc_.find(hw); b != ctx_orc_.end() || brk == "orc-by-hw")
    o = orcIdx(hw);
  else if (auto l = ctx_last_.find(hw); l != ctx_last_.end())
    o = l->second;
  else
    o = orcIdx(hw);
  ++bar_done[{orcs[o].ctaid, id}];
  hit("bar_epoch_counted");
}

void Kernel::checkBarEnd() {
  if (!have_bar_end) return;
  for (const auto &x : bar_end) {
    auto it = bar_done.find(x.first);
    const uint64_t got = it == bar_done.end() ? 0 : it->second;
    if (got != x.second)
      fail("syu: CTA %u's barrier %u completed %llu times; ccv-sim's barriers_end says %llu",
           x.first.first, x.first.second, (unsigned long long)got, (unsigned long long)x.second);
  }
  for (const auto &x : bar_done)
    if (!bar_end.count(x.first))
      fail("syu: CTA %u's barrier %u completed %llu times; barriers_end has no such barrier",
           x.first.first, x.first.second, (unsigned long long)x.second);
}

void printKernelReport(Kernel &k, Machine &m, const KernelEnd &e,
                       int violations) {
  // Each block's end-of-run check first (FI-25), so what it raises counts
  // in this kernel's check_failures.
  for (auto &b : m.blocks())
    if (b) b->runEnded(e.finished);
  uint64_t overflows = 0, leaks = 0, cor_late = 0;
  for (unsigned s = 0; s != kNumSlots; ++s) {
    overflows += m.rx(s).overflows();
    leaks += m.rx(s).leaks();
    // Credit on receipt (AR's rev 322 (b)): the wrapper credited each
    // message the cycle it was presented, so the block must have taken it
    // then. A landed message left a cycle, or never taken, is a check
    // failure in both hosts, named by its channel.
    if (const uint64_t n = m.rx(s).corLate()) {
      cor_late += n;
      const ChanInst &ci = m.chanInstOf(s);
      k.fail("%s: credit on receipt, slot %u: a landed message left %llu message-cycle(s) "
             "past the cycle it was presented, taken late or dropped",
             kChans[ci.chan].name, s - ci.slot_base, (unsigned long long)n);
    }
  }
  // The declared credit exemptions' witnesses beside the bank (AR 436,
  // TI-619): no credit-free send of a payload its channel does not exempt,
  // no credit back past a sender's depth (for a message that held none),
  // no release past what a receiver took, and no exemption a receiver
  // could not take. Each names its slot.
  for (unsigned s = 0; s != kNumSlots; ++s) {
    const ChanInst &ci = m.chanInstOf(s);
    const char *nm = kChans[ci.chan].name;
    const unsigned sl = s - ci.slot_base;
    if (const uint64_t n = m.tx(s).badExempt())
      k.fail("%s: slot %u: %llu credit-free send(s) of a payload its exemption does not cover",
             nm, sl, (unsigned long long)n);
    if (const uint64_t n = m.tx(s).overCredit())
      k.fail(m.tx(s).level() ? "%s: slot %u: %llu credit(s) on a level channel, which owes none (TI-962 (b))"
                             : "%s: slot %u: %llu credit(s) back past the sender's depth, for messages that held none",
             nm, sl, (unsigned long long)n);
    if (const uint64_t n = m.rx(s).overReleased())
      k.fail("%s: slot %u: %llu release(s) past the messages taken", nm, sl,
             (unsigned long long)n);
    if (const uint64_t n = m.rx(s).badExempt())
      k.fail("%s: slot %u: %llu message(s) taken as credit-exempt where no credit is withheld",
             nm, sl, (unsigned long long)n);
  }
  // No stall (schema no_stall; WA-40): each slot that saw one fails the
  // run, named, with its count.
  for (unsigned s = 0; s != e.nostall.size(); ++s)
    if (const uint64_t n = e.nostall[s]) {
      const ChanInst &ci = m.chanInstOf(s);
      k.fail("%s: no stall, slot %u: stalled %llu cycle(s); its receiver promises never "
             "to stall (schema no_stall, WA-40)",
             kChans[ci.chan].name, s - ci.slot_base, (unsigned long long)n);
    }
  k.cut_short = !e.finished;
  if (k.cut_short)
    std::fprintf(stderr, "kernel %s: stopped at the cycle cap before it finished; "
                 "raise --cycles (the default 20000 is short at a high CCV_TB_LATENCY)\n",
                 k.name.c_str());
  if (!k.cut_short && !k.mce_done) k.checkBarEnd();  // a machine-check kill ends the CTA mid-phase
  const KernelReport r = compareFinal(k);
  const uint64_t from_fetch =
      k.fetched && e.finish >= k.first_fetch ? e.finish - k.first_fetch : 0;
  std::printf("KERNEL name=%s finished=%d cycles=%llu from_fetch=%llu retired=%llu "
              "issue_groups=%u order=%s gpr_mismatch=%u pred_mismatch=%u "
              "mem_mismatch=%u check_failures=%llu class_violations=%llu "
              "overflows=%llu credit_leaks=%llu cor_late=%llu channels_used=%u/%u violations=%d\n",
              k.name.c_str(), int(e.finished), (unsigned long long)e.finish,
              (unsigned long long)from_fetch, (unsigned long long)k.retired,
              [&] { unsigned n = 0; for (const Oracle &o : k.orcs) n += o.issue_groups; return n; }(),
              r.order_ok ? "ok" : "bad", r.gpr_mismatch, r.pred_mismatch,
              r.mem_mismatch, (unsigned long long)k.failures,
              (unsigned long long)k.class_violations,
              (unsigned long long)overflows, (unsigned long long)leaks,
              (unsigned long long)cor_late, r.channels_used, kNumChans,
              violations);
  std::printf("UNUSED %s\n", r.unused.c_str());
  // Each backpressured channel's longest wait from landing to take, over its
  // slots: the measure CCV_P_TIMEOUT_BP is a watchdog over (AR's response
  // TI-22). Not part of the KERNEL line the two hosts compare.
  // A credits_param channel (MA-5) reports the longest credit hold too,
  // landing to release, against its own watchdog (timeout_param, AR rev 350).
  for (const ChanInst &ci : kChanInsts) {
    const auto &ch = kChans[ci.chan];
    const bool cp = ch.credits != ccv::kCreditDepth;
    if (!ch.held && !cp) continue;
    uint64_t age = 0;
    for (unsigned s = 0; s != ch.rate; ++s)
      age = std::max({age, m.rx(ci.slot_base + s).maxAge(), m.rx(ci.slot_base + s).maxHold()});
    std::printf("BPAGE %s max=%llu watchdog=%u\n", ch.name, (unsigned long long)age,
                unsigned(ch.watchdog));
  }
  std::printf("COVER");
  for (const char *b : Kernel::kCoverBins)
    std::printf(" %s=%llu", b, (unsigned long long)(k.cover.count(b) ? k.cover.at(b) : 0));
  std::printf("\n");
  // AR-24's per-run measures, not coverage bins (no kernel need reach them):
  // redirects and the warp-cycles fetch waited on them, warp-cycles fetch
  // stalled with every checkpoint live, rets and calls fetched, DCU lookups
  // and those for frames (AR-23), warp-cycles a load waited behind an older
  // store of its warp (PF-42), and perfect fetch's taken and split branches.
  std::printf("PERF");
  for (const char *b : {"redirect", "redirect_wait", "ckpt_full", "branches", "br_resolved",
                        "br_resolve_cycles", "l1_miss", "mlc_warm_hit", "ret", "call", "dcu_lookups",
                        "frame_lookups", "st_ld_wait", "fet_perfect_taken", "fet_perfect_split"})
    std::printf(" %s=%llu", b, (unsigned long long)(k.cover.count(b) ? k.cover.at(b) : 0));
  std::printf("\n");
  // The read class's measures (AR 412 (3)): the read path's queue peaks
  // and their caps, the longest holds and the testbench's answered lines,
  // from the stubs that keep them. tools/read-class.py reads them.
  std::printf("READ");
  for (const auto &kv : k.cover)
    if (kv.first.compare(0, 3, "rd_") == 0)
      std::printf(" %s=%llu", kv.first.c_str() + 3, (unsigned long long)kv.second);
  std::printf(" memop_peak=%llu timeout_mem=%u\n",
              (unsigned long long)(k.cover.count("memop_entries_peak") ? k.cover.at("memop_entries_peak") : 0),
              unsigned(ccv::prov::kTimeoutMem));
  // MA's Phase 1 model's measures (CCV_DCU_IMPL=p1; MA-21), when it ran.
  bool p1 = false;
  for (const auto &kv : k.cover)
    if (kv.first.compare(0, 3, "p1_") == 0) {
      if (!p1) std::printf("P1");
      p1 = true;
      std::printf(" %s=%llu", kv.first.c_str(), (unsigned long long)kv.second);
    }
  if (p1) std::printf("\n");
}

} // namespace skel
} // namespace ccv
