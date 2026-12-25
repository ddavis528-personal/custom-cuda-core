//===-- fet_test.cpp - FET model unit tests and port-exact microtests -----===//
//
// The core alone, at its ports, against FA's spec: each test drives what
// lands on FET's receivers cycle by cycle (a toy MIU, MLC and OOE) and holds
// what leaves its senders to the FET tab's numbers.
//
// The latencies are FET's own stage counts (F12, F14 (4)), at its ports: a
// message landing at t, an instruction leaving at the end of the cycle
// named. The in-skeleton versions add the links' latencies from params.
//
// Usage: fet-test            every test; exit 1 on any failure
//        fet-test --controls every negative control; each must make some
//                            test fail, and the line names which
//        fet-test --count    the number of tests and controls
//===----------------------------------------------------------------------===//
#include "fet_core.h"
#include "ccv_params.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <map>
#include <deque>
#include <set>
#include <string>
#include <vector>

using namespace ccv::fet;

namespace {

// ---- The spec's numbers (FET tab), at FET's ports --------------------------
// F13 (2)'s stated latencies are lat:: (fet_core.h), which the live checks
// read too; the kill ack's bound is the param (FI-24).
constexpr uint64_t kRedirectLbHit = lat::kRedirectLb;   // F6, F12: first instruction at the end of t+4
constexpr uint64_t kRedirectIcHit = lat::kRedirectIc;   // F6, F16 (3): t+8 on an I-cache hit
constexpr uint64_t kLaunchIcHit = lat::kLaunchIc;       // F12, F16 (3): launch to first fetch, I-cache hit
constexpr uint64_t kJumpBubble = lat::kJumpBubble;      // F1, F14 (4): D at d, the target's D at d+2
constexpr uint64_t kLbMissExtra = lat::kLbMissExtra;    // F2, F16 (3): a line-buffer miss that hits the I-cache
constexpr uint64_t kFillToUse = 1;       // F16 (4): fill lands at t, D at t+1
constexpr uint64_t kSwitchEmpty = lat::kSwitchEmpty;   // F14 (4): a min-PC switch, D at d then d+3
constexpr uint64_t kFairEmpty = 1;       // F14 (4): the override's switch, P overlapped
constexpr uint64_t kMergeBubble = 1;     // FI-6 (3): D at d, the merge PC's at d+2
constexpr uint64_t kReleaseToP = 2;      // F14 (5): a release at t, P at t+2
constexpr uint64_t kPToD = 2;            // F14 (4): P at d+1, its D at d+3 (line-buffer hit)
constexpr uint64_t kStaleToP = 2;        // FI-16 (b): a stop at d, P at d+2 past the stale tree
constexpr uint64_t kRestoreIcHit = lat::kRestoreIc;   // F13, F16 (3): ccv_pca_fet_mig to first fetch, I-cache hit
constexpr unsigned kKillAckBound = ccv::prov::kFetKillAckBound;   // CCV_FET_KILL_ACK_BOUND (prov., FA-23 (1))

// ---- Encodings (ISA v1.9, section 3) ----------------------------------------
struct Asm {
  std::vector<uint8_t> b;
  uint64_t base;
  explicit Asm(uint64_t base_) : base(base_) {}
  uint64_t pc() const { return base + b.size(); }
  uint64_t put(uint64_t w, unsigned n) {
    const uint64_t at = pc();
    for (unsigned k = 0; k != n; ++k) b.push_back(uint8_t(w >> (8 * k)));
    return at;
  }
  // A Format A ALU op, distinct by its payload.
  uint64_t alu(unsigned tag) { return put(uint64_t(tag & 0x3ffffff) << 6, 4); }
  uint64_t k16(unsigned op, unsigned f = 0) { return put((f << 8) | (op << 2) | 2u, 2); }
  uint64_t j16(unsigned f = 0) { return put((f << 2) | 1u, 2); }
  uint64_t b48(uint32_t imm) { return put(uint64_t(imm) << 32 | (3u << 2) | 3u, 6); }
  static uint64_t eBra(int64_t off) { return (uint64_t(off) & 0x1fffff) << 11 | (0xAu << 2); }
  static uint64_t eBraPred(int64_t off, unsigned q = 1) {
    const uint64_t o = uint64_t(off);
    return (o & 0xffff) << 11 | uint64_t(q & 7) << 27 | ((o >> 16) & 3) << 30 | (1u << 6) | (0xAu << 2);
  }
  static uint64_t eCall(int64_t off, unsigned rd = 14) {
    return (uint64_t(off) & 0x1ffff) << 15 | uint64_t(rd) << 11 | (2u << 6) | (0xAu << 2);
  }
  /// A 32-bit control op whose target is `to`.
  uint64_t bra(uint64_t to) { return put(eBra((int64_t(to) - int64_t(pc() + 4)) / 2), 4); }
  uint64_t braPred(uint64_t to) { return put(eBraPred((int64_t(to) - int64_t(pc() + 4)) / 2), 4); }
  uint64_t call(uint64_t to) { return put(eCall((int64_t(to) - int64_t(pc() + 4)) / 2), 4); }
  uint64_t braShort(uint64_t to) {
    return k16(49, unsigned(((int64_t(to) - int64_t(pc() + 2)) / 2) & 0xff));
  }
  uint64_t exit() { return k16(54); }
  uint64_t ret(unsigned rs = 14) { return k16(53, rs << 4); }
  uint64_t barWait(unsigned id = 0) { return k16(52, id); }
  uint64_t nanowait() { return put((5u << 6) | (0xAu << 2), 4); }
  void padTo(uint64_t to) {
    while (pc() < to && pc() % 4) k16(0);
    while (pc() < to) alu(0x55);
  }
};

// ---- The toy neighbours -------------------------------------------------------
struct Sent { uint64_t at; InstrOut i; };

struct Harness {
  Cfg cfg;
  Core core;
  uint64_t now = 0;
  std::map<uint64_t, uint8_t> mem;            // VA -> code byte
  static constexpr uint64_t kPpnOff = 0x40;   // PA page = VA page + this
  unsigned walk_lat = 12, fill_lat = 20, credit_lat = 1;   // an OOE that drains at once
  bool auto_credits = true;
  int free_jumps = -1;   // >= 0: the toy OOE frees each jump's checkpoint this many cycles after it
  uint32_t quiet = 0;    // tier-1 slots whose warp OOE has sent a notice for: it frees nothing more
  std::multimap<uint64_t, std::function<void(In &)>> sched;
  std::vector<Sent> sent;
  std::vector<std::pair<uint64_t, IfillOut>> ifills;
  std::vector<std::pair<uint64_t, ItlbOut>> walks;
  std::vector<std::string> fails;
  std::map<std::string, uint64_t> bins;
  std::vector<std::pair<uint64_t, MigState>> pca;   // ccv_fet_pca_mig, by send cycle
  uint64_t ack_at = UINT64_MAX;                     // the kill ack's last rise
  bool ack_up = false;
  std::vector<uint64_t> inval_done;
  uint64_t fill_free_at = 0;   // the toy MLC spaces fills two cycles apart
  std::deque<uint64_t> fill_land;   // when set, the next fills land at these cycles instead
  uint64_t bounds = 0xffffffff00000000ull;   // code_bounds: first VPN [31:0], last [63:32] (all code)
  /// A toy OOE that resolves guarded branches (F18's tests): outcome(pc, n)
  /// says whether the n-th right-path execution of the branch at pc takes
  /// (every lane of its group). A right prediction frees its checkpoint
  /// resolve_lat cycles after it is sent; a wrong one redirects to the
  /// other side with a new epoch. Jumps free; a ret redirects to ret_to(pc).
  /// A resolution whose epoch has moved on (a wrong path's) is dropped.
  std::function<bool(uint64_t pc, uint64_t n)> outcome;
  std::function<uint64_t(uint64_t pc)> ret_to;
  unsigned resolve_lat = 6;
  unsigned epoch_ctr = 0;
  std::map<uint64_t, uint64_t> execs;          // right-path resolutions by PC
  std::map<std::pair<unsigned, uint64_t>, uint64_t> execw;   // ... by warp and PC: outcome's n
  std::vector<uint64_t> trace;                 // right-path PCs of resolved controls, in order
  std::deque<std::pair<uint64_t, InstrOut>> pend;   // sent controls, to resolve in order
  /// The toy OOE's resolutions due now, in order; one redirect a cycle.
  void resolve(In &in) {
    while (!pend.empty() && pend.front().first <= now && !in.redirect) {
      const InstrOut io = pend.front().second;
      pend.pop_front();
      if (io.epoch != core.epoch(io.warp) || !(core.ckptLive(io.tier1) >> io.ckpt & 1u)) continue;
      const Pre p = predecode(io.instr);
      const uint64_t next = io.pc + p.bytes, tgt = next + uint64_t(2 * p.off);
      trace.push_back(io.pc);
      ++execs[io.pc];
      const uint64_t n = execw[{io.warp, io.pc}]++;
      auto redir = [&](uint64_t target, uint32_t taken) {
        epoch_ctr = (epoch_ctr + 1) % 8;
        RedirectIn r;
        r.warp = io.warp; r.tier1 = io.tier1; r.ckpt = io.ckpt; r.taken = taken; r.target = target;
        r.epoch = epoch_ctr;
        in.redirect = r;
        // The warp's younger controls are on the wrong path: OOE flushes
        // them now. The epoch check alone would let one resolve next cycle,
        // before FET applies the redirect (seen once L0 issues a control a
        // cycle).
        for (auto it = pend.begin(); it != pend.end();)
          it = it->second.warp == io.warp ? pend.erase(it) : it + 1;
      };
      if (io.kind == Kind::Ret) { redir(ret_to ? ret_to(io.pc) : next, io.group); continue; }
      const bool tk = io.kind == Kind::Jump || outcome(io.pc, n);
      if (tk == io.pred_taken) in.ckpt_free = in.ckpt_free.value_or(0) | uint64_t(1) << (io.tier1 * cfg.ckpts + io.ckpt);
      else redir(tgt, tk ? io.group : 0u);
    }
  }
  std::set<uint64_t> noexec;                 // virtual pages the toy MIU refills without execute

  /// Every harness's bins, summed for --pairs (M0 item 4's report).
  static std::map<std::string, uint64_t> &allBins() { static std::map<std::string, uint64_t> m; return m; }
  ~Harness() { for (const auto &b : bins) allBins()[b.first] += b.second; }
  explicit Harness(const Cfg &c) : cfg(c), core(c) {
    core.on_fail = [this](const std::string &m) { fails.push_back(m); };
    core.on_bin = [this](const char *n, uint64_t v) { bins[n] += v; };
  }
  /// A byte of the image; outside it, every halfword is an exit, so a warp
  /// that runs off its code ends.
  uint8_t byteAt(uint64_t va) const {
    auto m = mem.find(va);
    return m != mem.end() ? m->second : va & 1 ? 0x00 : uint8_t((54u << 2) | 2u);
  }
  void load(const Asm &a) {
    for (size_t k = 0; k != a.b.size(); ++k) mem[a.base + k] = a.b[k];
  }
  void at(uint64_t t, std::function<void(In &)> f) { sched.emplace(t, std::move(f)); }
  void launch(uint64_t t, unsigned warp, unsigned tier1, uint64_t pc, uint32_t live = ~0u) {
    at(t, [=](In &in) {
      if (in.launch) fails.push_back("harness: two launches in one cycle");
      in.launch = LaunchIn{warp, tier1, 0, pc, bounds, live};
    });
  }
  void redirect(uint64_t t, unsigned warp, unsigned tier1, unsigned ck, uint64_t target,
                unsigned epoch, uint32_t taken = ~0u) {
    at(t, [=](In &in) {
      RedirectIn r;
      r.warp = warp; r.tier1 = tier1; r.ckpt = ck; r.taken = taken; r.target = target; r.epoch = epoch;
      in.redirect = r;
    });
  }
  void freeCk(uint64_t t, unsigned tier1, unsigned ck) {
    at(t, [=](In &in) { in.ckpt_free = in.ckpt_free.value_or(0) | uint64_t(1) << (tier1 * cfg.ckpts + ck); });
  }
  void credit(uint64_t t, unsigned tier1, unsigned n, bool released = false) {
    at(t, [=](In &in) { in.credits.push_back({tier1, n, released}); });
  }
  void release(uint64_t t, unsigned warp, uint32_t lanes) {
    at(t, [=](In &in) { in.releases.push_back({warp, lanes}); });
  }
  /// kill_valid at t: the mask and epoch land at t+1.
  void kill(uint64_t t, uint32_t mask, unsigned epoch = 7) {
    at(t + 1, [=](In &in) { in.kill = KillIn{mask, epoch}; });
  }
  /// An epoch notice (a kill's or a demotion's, by the held kill mask).
  void notice(uint64_t t, unsigned warp, unsigned epoch, unsigned tier1 = 0) {
    at(t, [=](In &in) {
      RedirectIn r;
      r.warp = warp; r.tier1 = tier1; r.epoch = epoch; r.epoch_only = true;
      in.redirect = r;
    });
  }
  void beat(uint64_t t, unsigned warp, uint32_t lanes, uint64_t pc, bool held = false, bool hlong = false,
            bool own = false) {
    at(t, [=](In &in) {
      RedirectIn r;
      r.warp = warp; r.taken = lanes; r.target = pc; r.epoch_only = r.rewind = true;
      r.rewind_held = held; r.held_long = hlong; r.own_pc = own;
      in.redirect = r;
    });
  }
  void mig(uint64_t t, unsigned warp, unsigned tier1, bool restore) {
    at(t, [=](In &in) { in.mig_cmd = MigCmdIn{warp, tier1, restore, 0, restore ? bounds : 0}; });
  }
  void pcaIn(uint64_t t, const MigState &m) {
    at(t, [=](In &in) { in.mig = m; });
  }
  void inval(uint64_t t) {
    at(t, [](In &in) { in.inval = true; });
  }
  /// Run until an instruction at pc is sent at or after t0 (or `limit`
  /// cycles pass); the instruction, or null.
  const Sent *runUntil(uint64_t pc, uint64_t t0, uint64_t limit = 400) {
    const uint64_t end = now + limit;
    while (now < end) {
      if (const Sent *s = firstAt(pc, t0)) return s;
      step();
    }
    return firstAt(pc, t0);
  }
  /// The last D cycle of lanes `g` before cycle t.
  uint64_t lastD(uint32_t g, uint64_t t) const {
    uint64_t d = 0;
    for (const Sent &s : sent)
      if (s.i.group == g && s.i.d_cycle < t) d = std::max(d, s.i.d_cycle);
    return d;
  }
  void step() {
    In in;
    // Taken out before they run: one may schedule more, for this cycle on.
    std::vector<std::function<void(In &)>> fs;
    auto r = sched.equal_range(now);
    for (auto it = r.first; it != r.second; ++it) fs.push_back(std::move(it->second));
    sched.erase(r.first, r.second);
    for (auto &f : fs) f(in);
    resolve(in);
    Out out;
    core.step(now, in, out);
    if (out.pca_mig) pca.push_back({now, *out.pca_mig});
    if (out.kill_ack && !ack_up) ack_at = now;
    ack_up = out.kill_ack;
    if (out.inval_done) inval_done.push_back(now);
    for (const InstrOut &i : out.instrs) {
      sent.push_back({now, i});
      if (auto_credits) credit(now + credit_lat, i.tier1, i.slots);
      if (outcome && (i.kind == Kind::Branch || i.kind == Kind::Jump || i.kind == Kind::Ret))
        pend.push_back({now + resolve_lat, i});
      if (free_jumps >= 0 && i.kind == Kind::Jump) {
        // A redirect may have freed it first (a wrong-path jump): no free then.
        const unsigned t1 = i.tier1, ck = i.ckpt;
        at(now + unsigned(free_jumps), [this, t1, ck](In &in) {
          if ((core.ckptLive(t1) >> ck & 1u) && !(quiet >> t1 & 1u))
            in.ckpt_free = in.ckpt_free.value_or(0) | uint64_t(1) << (t1 * cfg.ckpts + ck);
        });
      }
    }
    if (out.ifill) {
      ifills.push_back({now, *out.ifill});
      const IfillOut f = *out.ifill;
      uint64_t t = std::max(now + fill_lat, fill_free_at);
      fill_free_at = t + 2;
      if (!fill_land.empty()) { t = fill_land.front(); fill_land.pop_front(); }
      const uint64_t va = f.pa - (kPpnOff << cfg.page_shift);
      at(t, [this, f, va](In &in) {
        FillIn fi;
        fi.req_id = f.req_id;
        for (unsigned k = 0; k != cfg.line; ++k) fi.data.push_back(byteAt(va + k));
        in.fill = fi;
      });
    }
    if (out.itlb) {
      walks.push_back({now, *out.itlb});
      const uint64_t vpn = out.itlb->vpage;
      const uint64_t ex = noexec.count(vpn) ? 0 : uint64_t(1) << 32;   // execute [32] (FA-31 (2))
      at(now + walk_lat, [vpn, ex](In &in) { in.itlb_refill = (vpn + kPpnOff) | ex; });
    }
    ++now;
  }
  void run(uint64_t n) { for (uint64_t k = 0; k != n; ++k) step(); }
  void runTo(uint64_t t) { while (now < t) step(); }
  /// Until the first I-cache fill has left (a cold launch's walk, then its
  /// miss), at most `bound` cycles.
  void runToFill(uint64_t bound = 60) { for (uint64_t k = 0; k != bound && ifills.empty(); ++k) step(); }
  /// The first instruction sent at or after cycle t with this pc, or null.
  const Sent *firstAt(uint64_t pc, uint64_t t = 0) const {
    for (const Sent &s : sent)
      if (s.i.pc == pc && s.at >= t) return &s;
    return nullptr;
  }
  /// Every sent instruction's bytes match the image.
  bool bytesOk(std::string &why) const {
    for (const Sent &s : sent) {
      if (s.i.fault) {   // F7: no bytes; VA[47:32] in instr[15:0]
        if (s.i.instr != (s.i.pc >> 32 & 0xffffu) || s.i.slots != 1) {
          why = "a fault's instr is not VA[47:32], or it is not one slot";
          return false;
        }
        continue;
      }
      const unsigned n = 2 * (s.i.len_code + 1);
      for (unsigned k = 0; k != n; ++k) {
        const uint8_t want = byteAt(s.i.pc + k);
        if (uint8_t(s.i.instr >> (8 * k)) != want) {
          char b[128];
          std::snprintf(b, sizeof b, "pc %llx byte %u is %02x, image %02x", (unsigned long long)s.i.pc,
                        k, unsigned(uint8_t(s.i.instr >> (8 * k))), want);
          why = b;
          return false;
        }
      }
    }
    return true;
  }
};

// ---- The tests -------------------------------------------------------------
struct Ctx {
  std::string brk;
  std::string why;
  bool ok = true;
  void expect(bool c, const char *fmt, ...) {
    if (c || !ok) return;
    ok = false;
    char b[512];
    va_list ap;
    va_start(ap, fmt);
    std::vsnprintf(b, sizeof b, fmt, ap);
    va_end(ap);
    why = b;
  }
  Cfg cfg() const {
    Cfg c; c.brk = brk; c.kill_ack_bound = kKillAckBound; c.mig_wait_bound = ccv::prov::kFetMigWaitBound;
    // F18 (10)'s sizes from the params (TI-997), as fet_block sets them.
    c.ftq = ccv::kFetFtqBlocks; c.bp_pipes = ccv::kFetBpPipes; c.l0 = ccv::kFetL0Entries;
    c.upd_q = ccv::kFetUpdqEntries; c.ras = ccv::kFetRasEntries; c.bp_loop = ccv::kFetBpLoop;
    return c;
  }
  void clean(const Harness &h) {
    expect(h.fails.empty(), "core: %s", h.fails.empty() ? "" : h.fails.front().c_str());
    std::string w;
    const bool b = h.bytesOk(w);
    expect(b, "bytes: %s", w.c_str());
  }
};

/// Warm the I-cache and ITLB with the lines of [lo, hi): a warp on tier-1
/// slot 3 launched at each line's start in turn runs on to its exit, and
/// the toy OOE frees whatever checkpoints it took before the next launch.
uint64_t warm(Harness &h, uint64_t lo, uint64_t hi) {
  uint64_t t = h.now;
  for (uint64_t l = lo / h.cfg.line * h.cfg.line; l < hi; l += h.cfg.line) {
    h.launch(t, 31, 3, l);
    h.at(t + 150, [&h](In &in) {
      const uint64_t m = uint64_t(h.core.ckptLive(3)) << (3 * h.cfg.ckpts);
      if (m) in.ckpt_free = in.ckpt_free.value_or(0) | m;
    });
    // A warp still live then (a loop) is killed, with its notice, so the
    // slot is free for the next launch (slice 3 refuses a launch over it).
    h.at(t + 180, [&h](In &) {
      if (h.core.liveMask(3)) { h.kill(h.now, 1u << 31); h.notice(h.now + 4, 31, 1); }
    });
    t += 200;
  }
  h.runTo(t);
  h.ack_at = UINT64_MAX;
  return t;
}

void tPredecode(Ctx &c) {
  struct Row { uint64_t w; unsigned bytes; Kind k; unsigned slots; int64_t off; };
  const Row rows[] = {
      {0x0000u << 6, 4, Kind::None, 1, 0},
      {(5u << 2) | 1u, 2, Kind::None, 1, 0},                       // J
      {(7u << 8) | (3u << 2) | 2u, 2, Kind::None, 1, 0},           // K ALU
      {uint64_t(0x1234) << 32 | (3u << 2) | 3u, 6, Kind::None, 1, 0},
      {Asm::eBra(-3), 4, Kind::Jump, 1, -3},
      {Asm::eBra(0xfffff), 4, Kind::Jump, 1, 0xfffff},
      {Asm::eBraPred(-70000), 4, Kind::Branch, 1, -70000},
      {Asm::eBraPred(131071, 5), 4, Kind::Branch, 1, 131071},
      {Asm::eCall(-65536), 4, Kind::Jump, 1, -65536},
      {(uint64_t(0x80) << 8) | (49u << 2) | 2u, 2, Kind::Jump, 1, -128},   // bra.short
      // call.short: an ISA instruction no row claims (kOpUnclaimed), so the
      // table's none and one slot, as DEC's F-ILLEGAL is one (FI-19).
      {(uint64_t(0x05) << 8) | (50u << 2) | 2u, 2, Kind::None, 1, 0},
      {(53u << 2) | 2u, 2, Kind::Ret, 1, 0},
      {(54u << 2) | 2u, 2, Kind::Exit, 1, 0},
      {(52u << 2) | 2u, 2, Kind::BarWait, 1, 0},
      {(48u << 2) | 2u, 2, Kind::Chwidth, 1, 0},
      {(4u << 6) | (0xAu << 2), 4, Kind::BarWait, 1, 0},           // bar.wait.phase: its row's fet_kind (TI-872)
      {(5u << 6) | (0xAu << 2), 4, Kind::TimedWait, 1, 0},         // nanowait
      {(7u << 6) | (0xAu << 2), 4, Kind::TimedWait, 1, 0},         // mwait
      {(3u << 6) | (0xAu << 2), 4, Kind::None, 1, 0},              // bar.init
      {(uint64_t(0x8421) << 8) | (0xEu << 2), 4, Kind::Chwidth, 4, 0},   // chwidth.multi
      {0xEu << 2, 4, Kind::Chwidth, 1, 0},                         // ... its empty mask: 1 (F15 (14) (e))
      {(uint64_t(0x8421) << 8) | (1u << 6) | (0xEu << 2), 4, Kind::None, 1, 0},   // pmov
      {(0xBu << 11) | (8u << 6) | (0x8u << 2), 4, Kind::None, 3, 0},   // ld.pred {P0,P1,P3}
      {(0xFu << 11) | (19u << 6) | (0x8u << 2), 4, Kind::None, 4, 0},  // st.pred.local
      {(0xFu << 11) | (1u << 6) | (0x8u << 2), 4, Kind::None, 1, 0},   // st.global
      {(8u << 6) | (0x8u << 2), 4, Kind::None, 1, 0},              // ld.pred, empty mask: 1 (slotsOfWord)
      {0x7e7u, 6, Kind::None, 1, 0},                               // Format M's tag, no row's opcode: 1
      {0x3a4u, 4, Kind::None, 1, 0},                               // a word no row claims
      {(2u << 6) | (0x9u << 2), 4, Kind::None, 2, 0},              // an atomic
      {uint64_t(1) << 32 | (16u << 6) | (0x9u << 2) | 3u, 6, Kind::None, 2, 0},  // CAS_G
  };
  for (const Row &r : rows) {
    const Pre p = predecode(r.w, c.brk.c_str());
    c.expect(p.bytes == r.bytes && p.kind == r.k && p.slots == r.slots && p.off == r.off,
             "%012llx: %u bytes %s %u slots off %lld; ISA says %u %s %u %lld", (unsigned long long)r.w,
             p.bytes, kindName(p.kind), p.slots, (long long)p.off, r.bytes, kindName(r.k), r.slots,
             (long long)r.off);
  }
}

/// A cold launch: the walk, the fill, then the straight line in order with
/// the image's bytes, and fill-to-use at its 2 cycles.
void tColdLaunch(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x10000);
  for (unsigned k = 0; k != 40; ++k) (k % 3 == 0) ? a.j16(k) : (k % 3 == 1) ? a.alu(k) : a.b48(k);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(400);
  c.clean(h);
  c.expect(h.walks.size() == 1, "%zu walks for one page", h.walks.size());
  c.expect(!h.ifills.empty(), "no fill");
  // Every instruction once, in order.
  uint64_t pc = a.base;
  for (const Sent &s : h.sent) {
    c.expect(s.i.pc == pc, "sent %llx, expected %llx", (unsigned long long)s.i.pc, (unsigned long long)pc);
    pc += 2 * (s.i.len_code + 1);
  }
  c.expect(pc == a.pc(), "stopped at %llx of %llx", (unsigned long long)pc, (unsigned long long)a.pc());
  c.expect(!h.sent.empty() && h.sent.back().i.final_exit, "the last exit is not marked final");
  // The first instruction: the fill lands at t, D at t+1, U at t+2 (F16 (4)).
  const uint64_t landed = h.ifills[0].first + h.fill_lat;   // the toy MLC's turnaround
  c.expect(!h.sent.empty() && h.sent[0].at == landed + kFillToUse + 1,
           "first instruction at %llu; fill landed %llu, expected %llu",
           (unsigned long long)(h.sent.empty() ? 0 : h.sent[0].at), (unsigned long long)landed,
           (unsigned long long)(landed + kFillToUse + 1));
}

/// Launch to first fetch on an I-cache hit: t+8 (F12, F16 (3)).
void tLaunchWarm(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x20000);
  for (unsigned k = 0; k != 6; ++k) a.alu(k);
  a.exit();
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.launch(t0, 1, 1, a.base);
  h.runTo(t0 + 40);
  c.clean(h);
  const Sent *s = h.firstAt(a.base, t0);
  c.expect(s && s->at == t0 + kLaunchIcHit, "launch at %llu: first instruction at %llu, expected t+%llu",
           (unsigned long long)t0, (unsigned long long)(s ? s->at : 0), (unsigned long long)kLaunchIcHit);
}

/// Two warps launched a cycle apart on warm lines: the banks take ce at most
/// every other cycle (MACRO-1's sram_ce_every_other), so at one access a
/// line (64 sets and up: F16 (13)'s 64 KiB, and 128 KiB) the second warp's
/// first instruction is 2 cycles behind the first's; at 32 sets (two
/// accesses a line, F16 (11)'s path), 4.
void tPortRate(Ctx &c) {
  for (unsigned sets : {256u, 128u, 64u, 32u}) {
    Cfg cfg = c.cfg();
    cfg.icache_sets = sets;
    Harness h(cfg);
    Asm a(0x38000);
    const uint64_t p1 = a.pc();
    for (unsigned k = 0; k != 4; ++k) a.alu(k);
    a.exit();
    a.padTo(0x38000 + cfg.line);
    const uint64_t p2 = a.pc();
    for (unsigned k = 0; k != 4; ++k) a.alu(10 + k);
    a.exit();
    h.load(a);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.sent.clear();
    // Launches come one a cycle, so the second warp's c0 would be a cycle
    // after the first's; the port moves it to 2 cycles after (4 at 32 sets,
    // where each warp's line takes two ce's).
    h.launch(t0, 1, 1, p1);
    h.launch(t0 + 1, 2, 2, p2);
    h.runTo(t0 + 40);
    c.clean(h);
    const Sent *s1 = h.firstAt(p1, t0), *s2 = h.firstAt(p2, t0);
    c.expect(s1 && s2, "%u sets: a warp sent nothing", sets);
    if (!c.ok) return;
    const uint64_t lo = std::min(s1->at, s2->at), hi = std::max(s1->at, s2->at);
    const uint64_t gap = cfg.icache_sets * cfg.icache_ways * cfg.chunk >= cfg.sram_min ? 2 : 4;
    c.expect(lo == t0 + kLaunchIcHit && hi == lo + gap,
             "%u sets: first instructions at t+%llu and t+%llu, expected t+%llu and %llu later", sets,
             (unsigned long long)(lo - t0), (unsigned long long)(hi - t0), (unsigned long long)kLaunchIcHit,
             (unsigned long long)gap);
  }
}

/// A straight line through a warm line: two instructions a cycle once the
/// queue fills, the whole line in the line buffer, and the next line asked
/// for as soon as A has taken the last chunk (F16 (2), (5)).
void tStraight(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x30000);
  for (unsigned k = 0; k != 64; ++k) a.alu(k);   // two lines of 4-byte ops
  a.exit();
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  const uint64_t hits0 = h.bins["ic_hit"];
  h.launch(t0, 1, 1, a.base);
  h.runTo(t0 + 120);
  c.clean(h);
  // c0 at t+2: chunk 0 enters the queue at c4 = t+6 (visible t+7), the
  // line buffer loads at c5 and A reads it from t+7 (F16 (2)). D at t+7
  // takes two of chunk 0's four; A delivers 16 bytes a cycle after.
  // The schedule, D cycle by instruction, from F1, F2 and F14 (9):
  std::vector<uint64_t> d;
  for (const Sent &s : h.sent) d.push_back(s.at - 1 - t0);
  // The first two issue together at t+7; at one access a line the stream
  // is then never short, because A delivers 16 bytes a cycle against D's 8.
  // At two accesses a line (32 sets, F16 (11) (4)) the line buffer is read
  // from c7 while the chunk entered the queue at c4: one empty D cycle after
  // each line's first chunk, the second line's too, early request and all.
  const bool two = h.cfg.icache_sets * h.cfg.icache_ways * h.cfg.chunk < h.cfg.sram_min;
  const size_t per_line = h.cfg.line / 4, per_chunk = h.cfg.chunk / 4;
  c.expect(d.size() == 65, "%zu instructions", d.size());
  for (size_t k = 0; c.ok && k + 1 < d.size() && k < 64; ++k) {
    const uint64_t want = 7 + k / 2 + (two ? (k >= per_chunk) + (k >= per_line + per_chunk) : 0);
    c.expect(d[k] == want, "instruction %zu at D t+%llu, expected t+%llu", k, (unsigned long long)d[k],
             (unsigned long long)want);
  }
  // One port read a line (the exit is in the third): the whole line is in
  // the line buffer, never a second read.
  c.expect(h.bins["ic_hit"] - hits0 == 3, "%llu I-cache reads for three lines",
           (unsigned long long)(h.bins["ic_hit"] - hits0));
}

/// F16 (10) (7), F16 (12): a slot waits on a line. A jump to a target in
/// that line keeps the wait, and the fill loads the queue at the target's
/// offset. A jump to another line clears it: the old line's fill installs
/// but loads nothing into the slot, which looks its new line up at once, its
/// own fill still out. A hit loads at c4; a miss takes the retry and asks
/// at the first c0 after its own fill lands.
void tJumpWait(Ctx &c) {
  static const char *const kCase[] = {"same line", "other line, a hit", "other line, a miss"};
  for (int cs = 0; cs != 3 && c.ok; ++cs) {
    const char *const name = kCase[cs];
    Harness h(c.cfg());
    const uint64_t base = 0x3c000, L1 = base + h.cfg.line, L2 = base + 2 * h.cfg.line;
    const uint64_t tgt = (cs ? L2 : L1) + 0x40;
    Asm a(base);
    a.bra(base + 0x78);   // the warm-up's path: straight to the exit below
    while (a.pc() < base + 0x70) a.alu(a.pc() & 0xff);
    const uint64_t j = a.bra(tgt);
    a.alu(0x77);
    a.exit();             // base + 0x78
    a.padTo(L1);
    while (a.pc() < L2 + h.cfg.line - 4) a.alu(a.pc() & 0xff);
    a.exit();
    h.load(a);
    warm(h, base, base + 1);   // the first line and its page only
    if (cs == 1) warm(h, L2, L2 + 1);
    const uint64_t t0 = h.now + 1;
    h.sent.clear();
    h.ifills.clear();
    std::map<std::string, uint64_t> b0 = h.bins;
    auto d = [&](const char *n) { return h.bins[n] - b0[n]; };
    h.launch(t0, 1, 1, base + 4);
    h.runToFill();
    const uint64_t land = h.ifills.empty() ? 0 : h.ifills[0].first + h.fill_lat;
    h.runTo(land);
    const uint64_t l0 = h.bins["fill_load"];
    h.runTo(land + 1);
    const uint64_t loads1 = h.bins["fill_load"] - l0;   // the slot loads at the landing, or not
    h.runTo(t0 + 150);
    c.clean(h);
    const Sent *sj = h.firstAt(j, t0), *st = h.firstAt(tgt, t0);
    c.expect(sj && st, "%s: the jump or its target was not sent", name);
    if (!c.ok) return;
    // Fills by line (the page offset: PA = VA + kPpnOff pages).
    const uint64_t pg = uint64_t(1) << h.cfg.page_shift;
    auto fillsOf = [&](uint64_t va) {
      std::vector<uint64_t> at;
      for (const auto &f : h.ifills)
        if (f.second.pa % pg == va % pg) at.push_back(f.first);
      return at;
    };
    const std::vector<uint64_t> f1 = fillsOf(L1), f2 = fillsOf(L2);
    c.expect(!h.ifills.empty() && h.ifills[0].second.pa % pg == L1 % pg,
             "%s: the first fill is not the next line's (the early request)", name);
    if (!c.ok) return;
    const uint64_t land1 = h.ifills[0].first + h.fill_lat;
    c.expect(sj->i.d_cycle < land1, "%s: the jump issued at %llu, after the next line's fill landed at %llu: the case went unchecked",
             name, (unsigned long long)sj->i.d_cycle, (unsigned long long)land1);
    c.expect(f1.size() == 1, "%s: %zu fills of the next line", name, f1.size());
    if (cs == 0) {
      c.expect(d("fill_shared") == 0 && d("jump_wait_kept") == 1,
               "%s: %llu shared, %llu waits kept; expected the wait kept on the one fill", name,
               (unsigned long long)d("fill_shared"), (unsigned long long)d("jump_wait_kept"));
      c.expect(st->at == land1 + kFillToUse + 1, "%s: the target at %llu, the fill landed %llu, expected %llu", name,
               (unsigned long long)st->at, (unsigned long long)land1, (unsigned long long)(land1 + kFillToUse + 1));
      continue;
    }
    c.expect(loads1 == 0, "%s: the old line's fill loaded the slot (%llu loads at its landing)", name,
             (unsigned long long)loads1);
    if (cs == 1) {
      // The hit loads at c4 while the fill is out: a jump into another line
      // that hits, as in jump (F1, F16 (3)).
      c.expect(f2.empty() && d("lookup_during_fill_hit") >= 1 && st->at < land1 &&
                   st->at - sj->at == 1 + kJumpBubble + kLbMissExtra,
               "%s: %zu fills of it, %llu lookups hit under the fill; the target %llu after the jump, at %llu with the fill landing at %llu",
               name, f2.size(), (unsigned long long)d("lookup_during_fill_hit"), (unsigned long long)(st->at - sj->at),
               (unsigned long long)st->at, (unsigned long long)land1);
      continue;
    }
    // The miss asks again at the first c0 after its own fill lands at t:
    // none next to the fill's writes (t+1, and t+3 at two accesses a line),
    // so c0 at t+2 a write, and the ifill at c2.
    const uint64_t n = h.cfg.icache_sets * h.cfg.icache_ways * h.cfg.chunk >= h.cfg.sram_min ? 1 : 2;
    const uint64_t ask = land1 + 2 * n + 2;
    c.expect(d("lookup_during_fill_miss") == 1 && d("lookup_retry") == 1 && f2.size() == 1 && f2[0] == ask,
             "%s: %llu lookups missed under the fill, %llu retried, %zu fills of it, asked at %llu; expected one each, asked at %llu",
             name, (unsigned long long)d("lookup_during_fill_miss"), (unsigned long long)d("lookup_retry"), f2.size(),
             (unsigned long long)(f2.empty() ? 0 : f2[0]), (unsigned long long)ask);
    if (!c.ok) return;
    const uint64_t land2 = std::max(f2[0] + h.fill_lat, land1 + 2);   // the toy MLC's spacing
    c.expect(st->at == land2 + kFillToUse + 1, "%s: the target at %llu, its fill landed %llu, expected %llu", name,
             (unsigned long long)st->at, (unsigned long long)land2, (unsigned long long)(land2 + kFillToUse + 1));
  }
}

/// F16 (10) (2), F16 (11) (5): fet_ic's one fill flop holds the newest
/// fill. A fill that lands before the previous one's last write drops the
/// rest of that install: the older line is not installed (its slot loaded
/// at its landing all the same), and the newer is. At one access a line the
/// write is at t+1, so only a slipped write leaves room for this; at two,
/// the toy MLC's fills 2 cycles apart meet it.
void tFillDrop(Ctx &c) {
  Harness h(c.cfg());
  const uint64_t base = 0x3e000, L1 = base + h.cfg.line, L2 = base + 2 * h.cfg.line;
  const bool two = h.cfg.icache_sets * h.cfg.icache_ways * h.cfg.chunk < h.cfg.sram_min;
  Asm a(base);
  for (unsigned k = 0; k != 4; ++k) a.alu(k);
  a.exit();
  a.padTo(L1);
  for (unsigned k = 0; k != 4; ++k) a.alu(10 + k);
  a.exit();
  a.padTo(L2);
  for (unsigned k = 0; k != 4; ++k) a.alu(20 + k);
  a.exit();
  h.load(a);
  const uint64_t t0 = warm(h, base, base + 1);
  const uint64_t T = t0 + 40;
  h.fill_land = {T, T + (two ? 2 : 1)};
  h.sent.clear();
  h.ifills.clear();
  std::map<std::string, uint64_t> b0 = h.bins;
  auto d = [&](const char *n) { return h.bins[n] - b0[n]; };
  h.launch(t0, 1, 1, L1);
  h.launch(t0 + 1, 2, 2, L2);
  if (!two) h.launch(T - 3, 3, 0, base);   // its c0 at T-1, its ce at T: L1's write slips to T+2
  h.runTo(T + 60);
  c.clean(h);
  c.expect(h.ifills.size() == 2, "%zu fills", h.ifills.size());
  c.expect(d("fill_install_dropped") == 1 && d("fill_write_slip") == (two ? 0u : 1u),
           "%llu installs dropped, %llu writes slipped; expected one dropped",
           (unsigned long long)d("fill_install_dropped"), (unsigned long long)d("fill_write_slip"));
  const Sent *s1 = h.firstAt(L1, t0), *s2 = h.firstAt(L2, t0);
  const uint64_t T2 = h.fill_land.empty() ? T + (two ? 2 : 1) : 0;
  c.expect(s1 && s1->at == T + kFillToUse + 1 && s2 && s2->at == T2 + kFillToUse + 1,
           "the slots did not load at their fills' landing (%llu, %llu)", (unsigned long long)(s1 ? s1->at : 0),
           (unsigned long long)(s2 ? s2->at : 0));
  if (!c.ok) return;
  // Again on both lines: the newer hits, the older misses and is filled again.
  h.ifills.clear();
  h.launch(T + 60, 4, 3, L2);
  h.runTo(T + 120);
  c.expect(h.ifills.empty(), "the newer fill's line was not installed");
  h.launch(T + 120, 5, 3, L1);
  h.runTo(T + 200);
  c.clean(h);
  c.expect(h.ifills.size() == 1, "the older fill's line: %zu fills, expected it missed (not installed)", h.ifills.size());
}

/// A taken jump costs one cycle; into another line, two more (F1, F2).
void tJump(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x40000);
  // Past the first chunk, so the line is in the line buffer when D meets the
  // jump (at two accesses a line it is there from c7, F16 (11) (4)).
  for (unsigned k = 0; k != 8; ++k) a.alu(1 + k);
  const uint64_t j1 = a.bra(a.pc() + 4 + 8);   // over two ops, same line
  a.alu(2); a.alu(3);
  const uint64_t t1 = a.alu(4);
  const uint64_t j2 = a.bra(0x40100);          // to another line, warm
  a.padTo(0x40100);
  const uint64_t t2 = a.alu(5);
  a.alu(6);
  a.exit();
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.launch(t0, 1, 1, a.base);
  h.runTo(t0 + 80);
  c.clean(h);
  const Sent *sj1 = h.firstAt(j1, t0), *st1 = h.firstAt(t1, t0), *sj2 = h.firstAt(j2, t0),
             *st2 = h.firstAt(t2, t0);
  c.expect(sj1 && st1 && sj2 && st2, "the jumps or their targets were not fetched");
  if (!c.ok) return;
  c.expect(sj1->i.kind == Kind::Jump && sj1->i.pred_taken, "a jump not predicted taken");
  c.expect(st1->at - sj1->at == 1 + kJumpBubble, "jump in the line: target %llu after, expected %llu",
           (unsigned long long)(st1->at - sj1->at), (unsigned long long)(1 + kJumpBubble));
  c.expect(st2->at - sj2->at == 1 + kJumpBubble + kLbMissExtra,
           "jump out of the line: target %llu after, expected %llu", (unsigned long long)(st2->at - sj2->at),
           (unsigned long long)(1 + kJumpBubble + kLbMissExtra));
  // Nothing between the jump and its target: the skipped ops never left.
  c.expect(!h.firstAt(j1 + 4, t0), "an op after a taken jump was sent");
  // A jump takes a checkpoint, pred_taken 1 (F15 (5)); OOE frees it.
  c.expect(h.core.ckptLive(1) == 0x3, "jumps' checkpoints live %x, expected 3", h.core.ckptLive(1));
}

/// F13 (2) live (FI-24): FET times every stated latency in every run, both
/// hosts, so the kernels in the SV-hosted top run the microtests too. On
/// tJump's program: the launch, the jump in the line and the jump out of it
/// are each checked once, and none fails. The same program with the jump
/// let through a cycle early (jump-free) or a line-buffer miss with no
/// I-cache read (lb-miss-free) must fail the live check itself; lat-skew is
/// its own control.
void tLive(Ctx &c) {
  auto run = [&](const std::string &brk, Harness *&out) {
    Cfg cfg = c.cfg();
    if (!brk.empty()) cfg.brk = brk;
    out = new Harness(cfg);
    Harness &h = *out;
    Asm a(0x40000);
    for (unsigned k = 0; k != 8; ++k) a.alu(1 + k);
    a.bra(a.pc() + 4 + 8);   // over two ops, same line
    a.alu(2); a.alu(3);
    a.alu(4);
    a.bra(0x40100);          // to another line, warm
    a.padTo(0x40100);
    a.alu(5);
    a.alu(6);
    a.exit();
    h.load(a);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.bins.clear();
    h.launch(t0, 1, 1, a.base);
    h.runTo(t0 + 80);
  };
  Harness *h = nullptr;
  run("", h);
  c.clean(*h);
  for (const char *b : {"lat_launch_ic", "lat_jump_lb", "lat_jump_ic"})
    c.expect(h->bins[b] == 1, "%s: %llu, expected 1", b, (unsigned long long)h->bins[b]);
  delete h;
  if (!c.brk.empty()) return;   // a control runs the program once, above
  for (const char *k : {"jump-free", "lb-miss-free"}) {
    run(k, h);
    bool live = false;
    for (const std::string &f : h->fails) live = live || f.find("F13 (2)") != std::string::npos;
    c.expect(live, "with %s the live check did not fire", k);
    delete h;
  }
}

/// Short, call and call.short jumps: targets by their own offset fields.
void tJumpForms(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x50000);
  const uint64_t s1 = a.braShort(a.pc() + 2 + 6);
  a.alu(1);
  a.k16(0);
  const uint64_t s2 = a.call(0x50040);
  a.padTo(0x50040);
  a.k16(1);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(300);
  h.freeCk(h.now, 0, 0);
  h.freeCk(h.now, 0, 1);
  h.run(5);
  c.clean(h);
  std::vector<uint64_t> pcs;
  for (const Sent &s : h.sent) pcs.push_back(s.i.pc);
  const std::vector<uint64_t> want = {s1, s2, 0x50040, 0x50042};
  c.expect(pcs == want, "fetched %zu instructions in another order", pcs.size());
}

/// A redirect: the first corrected instruction at t+4 from the line buffer,
/// t+8 from the I-cache (F16 (3)); the epoch stamped from the flop (F6, F14 (3)).
/// F17 (4)'s predictor, CCV_FET_PRED_BTFN (FA-37): a backward guarded branch is
/// predicted taken at D, pred_taken 1 with its checkpoint, the target's D
/// a jump's bubble on; a forward one stays not taken; with it off the
/// backward one is not taken (F5). A redirect with no lane taken sends the
/// group to the checkpoint's fall-through (F6, OA 726).
void tBtfn(Ctx &c) {
  for (int on = 0; on != 2 && c.ok; ++on) {
    Cfg cfg = c.cfg();
    cfg.pred_btfn = on;
    Harness h(cfg);
    Asm a(0x70000);
    a.alu(1);
    const uint64_t top = a.alu(2);
    a.alu(3);
    const uint64_t bwd = a.braPred(top);
    const uint64_t fwd = a.braPred(0x70040);
    for (unsigned k = 0; k != 6; ++k) a.alu(10 + k);
    a.exit();
    a.padTo(0x70040);
    a.alu(99);
    a.exit();
    h.load(a);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.sent.clear();
    h.free_jumps = -1;
    h.launch(t0, 1, 2, a.base);
    h.runTo(t0 + kLaunchIcHit + 6);
    const Sent *sb = h.firstAt(bwd, t0);
    c.expect(sb && sb->i.kind == Kind::Branch && sb->i.pred_taken == bool(on),
             "the backward branch was fetched %s, expected %s", sb && sb->i.pred_taken ? "taken" : "not taken",
             on ? "taken" : "not taken");
    if (!c.ok) return;
    if (!on) {
      const Sent *sf = h.firstAt(fwd, t0);
      c.expect(sf && sf->i.d_cycle == sb->i.d_cycle + 1 && !sf->i.pred_taken,
               "without the knob the forward branch does not follow at D d+1, not taken");
      continue;
    }
    const Sent *st = h.firstAt(top, sb->at);
    c.expect(st && st->i.d_cycle - sb->i.d_cycle == 1 + kJumpBubble, "the target's D %llu after, expected %llu",
             (unsigned long long)(st ? st->i.d_cycle - sb->i.d_cycle : 0), (unsigned long long)(1 + kJumpBubble));
    c.expect(!h.firstAt(fwd, t0), "the fall-through was fetched past a branch predicted taken");
    // OOE finds no lane taken: the group goes to the fall-through.
    const uint64_t t = h.now;
    h.redirect(t, 1, 2, sb->i.ckpt, top, 5, 0u);
    h.runTo(t + 20);
    c.clean(h);
    const Sent *sf = nullptr;
    for (const Sent &s : h.sent)
      if (!sf && s.i.epoch == 5 && s.at > t) sf = &s;
    c.expect(sf && sf->i.pc == fwd && sf->at == t + kRedirectLbHit,
             "after the redirect: %llx at %llu, expected the fall-through %llx at %llu",
             (unsigned long long)(sf ? sf->i.pc : 0), (unsigned long long)(sf ? sf->at : 0),
             (unsigned long long)fwd, (unsigned long long)(t + kRedirectLbHit));
    c.expect(sf && sf->i.kind == Kind::Branch && !sf->i.pred_taken, "the forward branch was predicted taken");
    c.expect(h.bins["btfn_taken"] >= 1, "btfn_taken: %llu", (unsigned long long)h.bins["btfn_taken"]);
  }
}

/// F17 (7)'s counters (model only, AR 603): a checkpoint counts at its
/// resolution, a free or a redirect to it, as branch_resolved or
/// jump_resolved by its kind; a branch redirect is mispredict_bwd or
/// mispredict_fwd by the offset's sign, and mispredict_div when its
/// taken_mask is neither empty nor the saved group; a ckpt_full cycle with a
/// jump's checkpoint live is ckpt_full_jump. Arm 0: the backward branch
/// mispredicts on part of its group; arm 1: the forward one on all of it.
/// Controls: bin-sign-swap, bin-kind-swap, div-any.
void tPredBins(Ctx &c) {
  using ull = unsigned long long;
  for (int arm = 0; arm != 2 && c.ok; ++arm) {
    Cfg cfg = c.cfg();
    cfg.pred_btfn = false;   // every guarded branch fetched not taken
    // F17 (8): in arm 0 the backward branch's checkpoint 0 is outside the
    // warm region; arm 1 has no boundary, so every twin equals its bin.
    if (arm == 0) cfg.ck_warm = [](unsigned, unsigned ck) { return ck != 0; };
    Harness h(cfg);
    Asm a(0xb0000);
    a.alu(1);
    const uint64_t top = a.alu(2);
    const uint64_t bb = a.braPred(top);       // backward: checkpoint 0
    const uint64_t fb = a.braPred(0xb0400);   // forward: checkpoint 1
    const uint64_t jp = a.bra(a.pc() + 8);    // a jump: checkpoint 2
    a.alu(3);
    a.alu(4);
    for (unsigned k = 0; k != 6; ++k) a.alu(10 + k);
    a.exit();
    a.padTo(0xb0400);
    a.alu(99);
    a.exit();
    h.load(a);
    h.free_jumps = -1;
    h.launch(0, 0, 0, a.base);
    h.run(300);
    const Sent *sb = h.firstAt(bb), *sf = h.firstAt(fb), *sj = h.firstAt(jp);
    c.expect(sb && sf && sj && sb->i.ckpt == 0 && sf->i.ckpt == 1 && sj->i.ckpt == 2 && sj->i.kind == Kind::Jump,
             "the branches and the jump took checkpoints 0, 1, 2");
    if (!c.ok) return;
    c.expect(h.bins["branch_resolved"] + h.bins["jump_resolved"] == 0, "counted at D, not at resolution");
    h.freeCk(h.now, 0, 2);   // the jump resolves taken
    h.run(3);
    if (arm == 0) {
      h.freeCk(h.now, 0, 1);   // the forward branch resolves right
      h.run(3);
      h.redirect(h.now, 0, 0, 0, top, 3, sb->i.group & (0u - sb->i.group));   // one lane of the group takes
    } else {
      h.redirect(h.now, 0, 0, 1, 0xb0400, 3, sf->i.group);   // every lane takes
      h.run(3);
      h.freeCk(h.now, 0, 0);
    }
    h.run(30);
    c.clean(h);
    auto b = [&](const char *n) { return (ull)h.bins[n]; };
    c.expect(b("jump_resolved") == 1 && b("branch_resolved") == 2, "arm %d: jump_resolved %llu (1), branch_resolved %llu (2)",
             arm, b("jump_resolved"), b("branch_resolved"));
    c.expect(b("mispredict_bwd") == (arm == 0) && b("mispredict_fwd") == (arm == 1),
             "arm %d: mispredict_bwd %llu, mispredict_fwd %llu", arm, b("mispredict_bwd"), b("mispredict_fwd"));
    c.expect(b("mispredict_div") == (arm == 0), "arm %d: mispredict_div %llu", arm, b("mispredict_div"));
    // pen_*: the redirect's penalty (FI-26 (8)), its parts summing to it,
    // and equal to F6's figure for its path when nothing held it.
    {
      ull hist = 0;
      for (const char *n : {"pen_le4", "pen_le8", "pen_9", "pen_10", "pen_le12", "pen_le16", "pen_le24", "pen_le32",
                            "pen_le64", "pen_gt64"})
        hist += b(n);
      c.expect(b("pen_n") == 1 && hist == 1 && b("pen_cycles") == b("pen_fixed") + b("pen_bp_late") + b("pen_other"),
               "arm %d: pen_n %llu, hist %llu, pen_cycles %llu = fixed %llu + bp_late %llu + other %llu", arm,
               b("pen_n"), hist, b("pen_cycles"), b("pen_fixed"), b("pen_bp_late"), b("pen_other"));
      const ull want = b("lat_redirect_lb") ? lat::kRedirectLb : lat::kRedirectIc;
      c.expect(!(b("lat_redirect_lb") || b("lat_redirect_ic")) || (b("pen_cycles") == want && b("pen_other") == 0),
               "arm %d: an unheld redirect's pen_cycles %llu (%llu), pen_other %llu", arm, b("pen_cycles"), want,
               b("pen_other"));
      c.expect(b("pen_n_warm") == (arm == 1), "arm %d: pen_n_warm %llu", arm, b("pen_n_warm"));
    }
    // The _warm twins (F17 (8)).
    c.expect(b("jump_resolved_warm") == 1 && b("branch_resolved_warm") == (arm == 0 ? 1u : 2u),
             "arm %d: jump_resolved_warm %llu (1), branch_resolved_warm %llu (%u)", arm, b("jump_resolved_warm"),
             b("branch_resolved_warm"), arm == 0 ? 1u : 2u);
    c.expect(b("mispredict_bwd_warm") == 0 && b("mispredict_div_warm") == 0 && b("mispredict_fwd_warm") == (arm == 1),
             "arm %d: mispredict_fwd_warm %llu, mispredict_bwd_warm %llu, mispredict_div_warm %llu", arm,
             b("mispredict_fwd_warm"), b("mispredict_bwd_warm"), b("mispredict_div_warm"));
  }
  // ckpt_full_jump: four checkpoints live and a fifth branch held, with and
  // without a jump among the four.
  for (int jump = 0; jump != 2 && c.ok; ++jump) {
    Cfg cfg = c.cfg();
    if (jump) cfg.warp_warm = [](unsigned) { return false; };   // the warp never reaches its boundary
    Harness h(cfg);
    h.free_jumps = -1;
    Asm a(0xb8000);
    if (jump) a.bra(a.pc() + 4);
    for (unsigned k = 0; k != (jump ? 4u : 5u); ++k) { a.alu(k); a.braPred(0xb8400); }
    a.alu(50);
    a.exit();
    h.load(a);
    h.launch(0, 0, 0, a.base);
    h.run(300);
    const unsigned long long full = h.bins["ckpt_full"], fj = h.bins["ckpt_full_jump"];
    c.expect(full > 0 && fj == (jump ? full : 0), "jump %d: ckpt_full %llu, ckpt_full_jump %llu", jump, full, fj);
    const unsigned long long fw = h.bins["ckpt_full_warm"], fjw = h.bins["ckpt_full_jump_warm"];
    c.expect(fw == (jump ? 0 : full) && fjw == 0, "jump %d: ckpt_full_warm %llu, ckpt_full_jump_warm %llu", jump, fw, fjw);
    c.expect(h.fails.empty(), "core: %s", h.fails.empty() ? "" : h.fails[0].c_str());
  }
}

void tRedirect(Ctx &c) {
  for (int far = 0; far != 2 && c.ok; ++far) {
    Harness h(c.cfg());
    Asm a(0x60000);
    a.alu(1);
    const uint64_t br = a.braPred(far ? 0x60200 : 0x60010);
    for (unsigned k = 0; k != 30; ++k) a.alu(10 + k);   // the not-taken path
    a.exit();
    a.padTo(0x60200);
    a.alu(99);
    a.exit();
    h.load(a);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.sent.clear();
    h.launch(t0, 1, 2, a.base);
    h.runTo(t0 + kLaunchIcHit + 2);
    const Sent *sb = h.firstAt(br, t0);
    c.expect(sb && sb->i.kind == Kind::Branch && !sb->i.pred_taken, "the branch was not fetched not-taken");
    if (!c.ok) return;
    const uint64_t t = h.now;
    const uint64_t tgt = far ? 0x60200 : 0x60010;
    h.redirect(t, 1, 2, sb->i.ckpt, tgt, 5);
    h.runTo(t + 20);
    c.clean(h);
    const Sent *st = nullptr;   // the corrected path's first, by its epoch
    for (const Sent &s : h.sent)
      if (!st && s.i.pc == tgt && s.i.epoch == 5 && s.at > t) st = &s;
    const uint64_t want = t + (far ? kRedirectIcHit : kRedirectLbHit);
    c.expect(st && st->at == want, "redirect at %llu (%s): target at %llu, expected %llu",
             (unsigned long long)t, far ? "I-cache" : "line buffer", (unsigned long long)(st ? st->at : 0),
             (unsigned long long)want);
    // Wrong-path instructions left under the old epoch; at most the one D
    // issued at t leaves after t; the corrected ones carry the new epoch.
    for (const Sent &s : h.sent) {
      if (s.at > t + 1 && s.i.epoch != 5)
        c.expect(false, "pc %llx left at %llu with epoch %u, after the redirect's epoch 5",
                 (unsigned long long)s.i.pc, (unsigned long long)s.at, s.i.epoch);
      if (s.at <= t + 1 && s.i.epoch != 0)
        c.expect(false, "pc %llx issued by t with the new epoch", (unsigned long long)s.i.pc);
    }
    // The check above is not vacuous: D issued at t, the cycle it landed.
    bool at_t = false;
    for (const Sent &s : h.sent) at_t = at_t || (s.i.d_cycle == t && s.i.warp == 1);
    c.expect(at_t, "D issued nothing at t, so the epoch's timing went unchecked");
    // Nothing D issued at t+1.
    for (const Sent &s : h.sent) c.expect(s.i.d_cycle != t + 1, "D issued at t+1");
    c.expect(h.core.ckptLive(2) == 0, "the redirect left checkpoints live: %x", h.core.ckptLive(2));
  }
}

/// Credits: deducted at D, back only on OOE's return (F14 (2)); a return
/// over the share is refused.
void tCredits(Ctx &c) {
  Harness h(c.cfg());
  h.auto_credits = false;
  Asm a(0x70000);
  for (unsigned k = 0; k != 20; ++k) a.alu(k);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(200);
  c.expect(h.sent.size() == size_t(h.cfg.decq_max), "%zu sent on %d credits", h.sent.size(), h.cfg.decq_max);
  c.expect(h.core.credits(0) == 0, "counter %d after spending its share", h.core.credits(0));
  const uint64_t t = h.now;
  h.credit(t, 0, 3);
  h.runTo(t + 10);
  c.expect(h.sent.size() == size_t(h.cfg.decq_max) + 3, "%zu sent after 3 returned", h.sent.size());
  // The return lands at t and D counts it at t (F15 (14) (b)); U sends at t+1.
  const Sent *s = h.firstAt(h.sent[size_t(h.cfg.decq_max)].i.pc);
  c.expect(s && s->at == t + 1, "after a return at %llu, the next left at %llu", (unsigned long long)t,
           (unsigned long long)(s ? s->at : 0));
  c.expect(h.fails.empty(), "core: %s", h.fails.empty() ? "" : h.fails[0].c_str());
  // Over the share: refused.
  h.credit(h.now, 0, 8);
  h.run(2);
  c.expect(!h.fails.empty(), "a return over the share was not refused");
}

/// Checkpoints: four live stall D at the fifth branch; a free at t lets D
/// take it at t+1; lowest index first (F14 (7)).
void tCkptFull(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x90000);
  std::vector<uint64_t> br;
  for (unsigned k = 0; k != 5; ++k) { a.alu(k); br.push_back(a.braPred(0x90400)); }
  a.alu(50);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(300);
  c.expect(h.core.ckptLive(0) == 0xf, "live %x with four branches out", h.core.ckptLive(0));
  c.expect(!h.firstAt(br[4]), "the fifth branch issued with every checkpoint live");
  const uint64_t t = h.now;
  h.freeCk(t, 0, 2);
  h.runTo(t + 6);
  const Sent *s = h.firstAt(br[4]);
  c.expect(s && s->at == t + 2 && s->i.ckpt == 2, "after freeing checkpoint 2 at %llu: fifth branch at %llu on %u",
           (unsigned long long)t, (unsigned long long)(s ? s->at : 0), s ? s->i.ckpt : 99);
  c.clean(h);
}

/// The age matrix: a redirect to checkpoint c frees c and every younger
/// one; a later free for a younger one is refused (V-46).
void tAgeMatrix(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0xa0000);
  std::vector<uint64_t> br;
  for (unsigned k = 0; k != 3; ++k) { a.alu(k); br.push_back(a.braPred(0xa0400)); }
  for (unsigned k = 0; k != 8; ++k) a.alu(20 + k);
  a.exit();
  a.padTo(0xa0400);
  a.alu(77);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(300);
  c.expect(h.core.ckptLive(0) == 0x7, "live %x", h.core.ckptLive(0));
  // Free 0 (resolved right), then redirect to 1: frees 1 and 2, keeps none.
  h.freeCk(h.now, 0, 0);
  h.run(3);
  c.expect(h.core.ckptLive(0) == 0x6, "after free 0: %x", h.core.ckptLive(0));
  h.redirect(h.now, 0, 0, 1, 0xa0400, 3);
  h.run(3);
  c.expect(h.core.ckptLive(0) == 0, "after the redirect to 1: %x", h.core.ckptLive(0));
  c.expect(h.fails.empty(), "core: %s", h.fails.empty() ? "" : h.fails[0].c_str());
  h.freeCk(h.now, 0, 2);
  h.run(2);
  c.expect(!h.fails.empty(), "a free for a checkpoint the redirect freed was not refused");
}

/// F15 (13)'s interim mode: D holds after a guarded branch until its free lands.
void tHoldAtBranch(Ctx &c) {
  Cfg cfg = c.cfg();
  cfg.hold_at_branch = true;
  Harness h(cfg);
  Asm a(0xb0000);
  a.alu(1);
  const uint64_t br = a.braPred(0xb0400);
  const uint64_t after = a.alu(2);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(200);
  c.expect(h.firstAt(br) && !h.firstAt(after), "D did not hold after the branch");
  const uint64_t t = h.now;
  h.freeCk(t, 0, h.firstAt(br)->i.ckpt);
  h.runTo(t + 6);
  const Sent *s = h.firstAt(after);
  c.expect(s && s->at == t + 2, "free at %llu: next at %llu", (unsigned long long)t,
           (unsigned long long)(s ? s->at : 0));
  c.expect(h.bins["hold_branch_cycles"] > 0, "the hold was not binned");
  c.clean(h);
}

/// F15 (15)'s interim mode: past a live guarded branch only admitted rows
/// issue; a refused one holds until the checkpoint frees. The test's
/// admitted rows stand in for TI's wrongPathRow: every word but alu(7).
void tRowHold(Ctx &c) {
  Cfg cfg = c.cfg();
  cfg.row_ok = [](uint64_t w, unsigned len) { return !(len == 4 && (w >> 6 & 0x3ffffff) == 7); };
  Harness h(cfg);
  Asm a(0xb8000);
  const uint64_t before = a.alu(7);   // refused, but no branch is live yet
  const uint64_t br = a.braPred(0xb8400);
  const uint64_t ok = a.alu(2);
  const uint64_t bad = a.alu(7);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(200);
  c.expect(h.firstAt(before) && h.firstAt(br) && h.firstAt(ok), "an admitted row did not issue");
  // The core's assertion first, so wp-row-skip is caught by it.
  c.expect(h.fails.empty(), "core: %s", h.fails.empty() ? "" : h.fails.front().c_str());
  c.expect(!h.firstAt(bad), "a refused row issued past the live branch");
  c.expect(h.bins["wp_row_hold"] > 0, "the row hold was not binned");
  const uint64_t t = h.now;
  h.freeCk(t, 0, h.firstAt(br)->i.ckpt);
  h.runTo(t + 6);
  const Sent *s = h.firstAt(bad);
  c.expect(s && s->at == t + 2, "free at %llu: refused row at %llu", (unsigned long long)t,
           (unsigned long long)(s ? s->at : 0));
  c.clean(h);
}

/// A relaunch while the slot's fill is out: the stale fill installs but
/// never loads the slot, which asks again and hits (F2's generation bit).
void tStaleGen(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0xc0000);
  for (unsigned k = 0; k != 4; ++k) a.alu(k);
  a.exit();
  a.padTo(0xc0080);
  const uint64_t pc2 = a.alu(9);   // the next line, also cold
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.runToFill();   // walk and fill out
  c.expect(h.ifills.size() == 1, "%zu fills out", h.ifills.size());
  // Kill warp 0 and relaunch slot 0 at the same line: the new warp waits on
  // the fill already out, which its generation refuses (the relaunch
  // flipped it; the kill does not: F15 (22) (b)).
  h.kill(h.now, 1u);
  h.launch(h.now + 4, 1, 0, a.base);
  h.run(200);
  c.clean(h);
  c.expect(h.bins["fill_stale_gen"] == 1, "the stale fill was not refused (%llu)",
           (unsigned long long)h.bins["fill_stale_gen"]);
  const Sent *s = h.firstAt(a.base);
  c.expect(s && s->i.warp == 1, "the first instruction was not the new warp's");
  (void)pc2;
}

/// F15 (22) (b)'s assertion fet_gen_wrap: a slot that takes two new
/// occupants while a fill it asked for is out has the asker's generation
/// again, so the return fails rather than load the third warp.
void tGenWrap(Ctx &c) {
  Harness h(c.cfg());
  h.fill_lat = 120;   // longer than two kills and relaunches
  Asm a(0xc8000);
  for (unsigned k = 0; k != 4; ++k) a.alu(k);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.runToFill();
  c.expect(h.ifills.size() == 1, "%zu fills out", h.ifills.size());
  h.kill(h.now, 1u);
  h.launch(h.now + 4, 1, 0, a.base);
  h.kill(h.now + 8, 1u << 1);
  h.launch(h.now + 12, 2, 0, a.base);
  h.run(200);
  c.expect(h.bins["fet_gen_wrap"] >= 1 && !h.fails.empty() &&
               h.fails.front().find("fet_gen_wrap") != std::string::npos,
           "two occupants under one fill: %s", h.fails.empty() ? "no failure" : h.fails.front().c_str());
}

/// F15 (22) (f)'s assertion: a quiet kill's notice may not land after the
/// launch that cleared the warp's held bit. Naming the killed slot while the
/// warp is relaunched elsewhere fails; naming the slot it was relaunched
/// into is counted (FET cannot tell it from the new occupant's).
void tKillLate(Ctx &c) {
  for (unsigned same = 0; same != 2; ++same) {
    Harness h(c.cfg());
    Asm a(0xc9000);
    for (unsigned k = 0; k != 4; ++k) a.alu(k);
    a.exit();
    h.load(a);
    h.launch(0, 0, 0, a.base);
    h.runTo(20);
    h.kill(h.now, 1u);   // quiet: no checkpoint, credits full
    h.run(10);
    c.expect(h.ack_up, "the quiet kill was not acked");
    h.launch(h.now, 0, same ? 0 : 1, a.base);
    h.notice(h.now + 3, 0, 5, 0);
    h.run(10);
    if (same) {
      c.expect(h.bins["kill_notice_after_relaunch"] == 1, "the ambiguous notice was not counted");
    } else {
      c.expect(!h.fails.empty() && h.fails.front().find("after its relaunch") != std::string::npos,
               "a kill notice after the relaunch: %s", h.fails.empty() ? "no failure" : h.fails.front().c_str());
    }
  }
}

/// Two slots missing one line share its fill: one request (F2).
void tSharedFill(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0xd0000);
  for (unsigned k = 0; k != 4; ++k) a.alu(k);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.launch(1, 1, 1, a.base);   // one launch a cycle on the channel
  h.run(200);
  c.clean(h);
  c.expect(h.ifills.size() == 1, "%zu fills for one line", h.ifills.size());
  c.expect(h.walks.size() == 1, "%zu walks for one page", h.walks.size());
  unsigned n = 0;
  for (const Sent &s : h.sent) n += s.i.pc == a.base;
  c.expect(n == 2, "the line's first op sent %u times for two warps", n);
}

/// One walk outstanding: a second slot's miss on another page waits (F3).
void tOneWalk(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0xe0000), b(0xf0000);
  a.alu(1); a.exit();
  b.alu(2); b.exit();
  h.load(a);
  h.load(b);
  h.launch(0, 0, 0, a.base);
  h.launch(1, 1, 1, b.base);
  h.run(300);
  c.clean(h);
  c.expect(h.walks.size() == 2, "%zu walks", h.walks.size());
  if (h.walks.size() == 2)
    c.expect(h.walks[1].first >= h.walks[0].first + h.walk_lat, "the second walk left at %llu, the first's refill at %llu",
             (unsigned long long)h.walks[1].first, (unsigned long long)(h.walks[0].first + h.walk_lat));
}

/// A converged barrier wait: marked, not parked; at most r slots past it
/// until OOE's released bit (TI-46 (b)).
void tHeldAhead(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x110000);
  a.alu(1);
  const uint64_t w = a.barWait();
  for (unsigned k = 0; k != 6; ++k) a.alu(10 + k);
  a.exit();
  h.load(a);
  h.launch(0, 0, 0, a.base);
  h.run(300);
  const Sent *sw = h.firstAt(w);
  c.expect(sw && sw->i.all_waiting, "the converged wait is not marked");
  size_t past = 0;
  for (const Sent &s : h.sent) past += s.i.pc > w;
  c.expect(past == h.cfg.held_ahead, "%zu past the held wait, r = %u", past, h.cfg.held_ahead);
  h.credit(h.now, 0, 0, true);
  h.run(50);
  c.clean(h);
  c.expect(h.sent.back().i.final_exit, "the warp did not finish after the release");
}

/// Two instructions a cycle, the second only after a none (F1).
void tPairRule(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x120000);
  for (unsigned k = 0; k != 8; ++k) a.alu(k);
  const uint64_t b = a.braPred(0x120400);
  const uint64_t n = a.alu(40);
  a.alu(41);
  a.exit();
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.launch(t0, 1, 1, a.base);
  h.runTo(t0 + 40);
  const Sent *sb = h.firstAt(b, t0), *sn = h.firstAt(n, t0);
  c.expect(sb && sn && sn->at == sb->at + 1, "the op after a branch left with it");
  c.expect(h.bins["pair"] > 0, "never two in a cycle");
}


// ---- Slice 2: divergence ------------------------------------------------------

/// Launch lanes 0 and 1 at a.base, whose second instruction is a guarded
/// branch to `taken_to`; redirect it with lane 1 taken. Returns the redirect's
/// cycle, or 0 when the branch never left.
uint64_t splitAt(Ctx &c, Harness &h, const Asm &a, uint64_t br, uint64_t taken_to) {
  const int fj = h.free_jumps;
  h.free_jumps = -1;
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.free_jumps = fj;
  h.sent.clear();
  h.launch(t0, 1, 2, a.base, 0x3u);
  const Sent *sb = h.runUntil(br, t0);
  c.expect(sb && sb->i.kind == Kind::Branch && sb->i.group == 0x3u, "the splitting branch was not fetched");
  if (!c.ok) return 0;
  const uint64_t t = h.now;
  h.redirect(t, 1, 2, sb->i.ckpt, taken_to, 1, 0x2u);
  return t;
}

/// A redirect splits the group: the pick at t+1 is the lower of target and
/// fall-through (F6). The fall-through's lane jumps above the other: the
/// registered tree names lane 1, D issues once more, and lane 1's group is
/// at D three cycles on, two empty (F1, F14 (4)).
void tSwitch(Ctx &c) {
  Harness h(c.cfg());
  h.free_jumps = 4;
  Asm a(0x130000);
  a.alu(1);
  const uint64_t br = a.braPred(0x130010);
  a.alu(10);                         // 0x08: lane 0's path
  const uint64_t jx = a.bra(0x130020);
  const uint64_t T = a.alu(20);      // 0x10: lane 1's path
  a.alu(21);
  a.exit();
  a.padTo(0x130020);
  const uint64_t X = a.alu(30);      // lane 0, past lane 1
  a.alu(31);
  a.alu(32);
  a.exit();
  h.load(a);
  const uint64_t t = splitAt(c, h, a, br, T);
  if (!t) return;
  h.run(80);
  c.clean(h);
  const Sent *f = nullptr;
  for (const Sent &s : h.sent)
    if (s.i.d_cycle > t && !f) f = &s;
  c.expect(f && f->i.pc == br + 4 && f->i.group == 0x1u,
           "the redirect pick issued %llx for %08x first, not the fall-through (the lower) for lane 0",
           (unsigned long long)(f ? f->i.pc : 0), f ? f->i.group : 0);
  const Sent *sx = h.firstAt(X, t + 2), *st = h.firstAt(T, t + 2), *sj = h.firstAt(jx, t + 2);
  c.expect(sx && st && sj && sx->i.group == 0x1u && st->i.group == 0x2u, "the groups did not split");
  if (!c.ok) return;
  c.expect(sx->i.d_cycle == sj->i.d_cycle + 1 + kJumpBubble, "X at D %llu after the jump at %llu",
           (unsigned long long)sx->i.d_cycle, (unsigned long long)sj->i.d_cycle);
  const uint64_t d = h.lastD(0x1u, st->i.d_cycle);
  c.expect(st->i.d_cycle == d + 1 + kSwitchEmpty,
           "lane 0's group last at D %llu, lane 1's at %llu: expected %llu empty cycles",
           (unsigned long long)d, (unsigned long long)st->i.d_cycle, (unsigned long long)kSwitchEmpty);
  c.expect(h.bins["switch"] >= 1, "no switch binned");
  c.expect(h.sent.back().i.final_exit, "the warp did not finish");
}

/// The fall-through runs into the other lane's PC: D ends before it, U
/// widens the group, D issues it for both lanes at d+2 (FI-6 (3)).
void tMerge(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x140000);
  a.alu(1);
  const uint64_t br = a.braPred(0x140010);
  a.alu(10);
  const uint64_t last = a.alu(11);
  const uint64_t T = a.alu(20);      // 0x10: the merge PC
  a.alu(21);
  a.exit();
  h.load(a);
  const uint64_t t = splitAt(c, h, a, br, T);
  if (!t) return;
  h.run(60);
  c.clean(h);
  const Sent *sl = h.firstAt(last, t + 2), *st = h.firstAt(T, t + 2);
  c.expect(sl && st, "the paths were not fetched");
  if (!c.ok) return;
  c.expect(sl->i.group == 0x1u && st->i.group == 0x3u, "merged group %08x at the merge PC", st->i.group);
  c.expect(st->i.d_cycle == sl->i.d_cycle + 1 + kMergeBubble, "the merge PC at D %llu, the last before at %llu",
           (unsigned long long)st->i.d_cycle, (unsigned long long)sl->i.d_cycle);
  unsigned n = 0;
  for (const Sent &s : h.sent) n += s.i.pc == T && s.at > t + 1;
  c.expect(n == 1, "the merge PC issued %u times", n);
  c.expect(h.bins["merge"] == 1, "%llu merges", (unsigned long long)h.bins["merge"]);
}

/// Lane 0 spins below lane 1. The override hands lane 1's group a pick
/// after the count (ccv-sim's N - 1, or F1's N), P overlapping the last D
/// (one empty cycle, F14 (4)); F13's bound holds throughout.
void tFair(Ctx &c) {
  Harness h(c.cfg());
  h.free_jumps = 3;
  Asm a(0x150000);
  a.alu(1);
  const uint64_t br = a.braPred(0x150040);
  const uint64_t L = a.alu(10);      // lane 0 spins here
  a.bra(L);
  a.padTo(0x150040);
  const uint64_t H = a.alu(50);      // lane 1
  a.alu(51);
  a.exit();
  h.load(a);
  const uint64_t t = splitAt(c, h, a, br, H);
  if (!t) return;
  h.run(h.cfg.lanes * h.cfg.fair_n + 200);
  c.clean(h);
  const Sent *sh = h.firstAt(H, t + 2);
  c.expect(sh && sh->i.group == 0x2u, "lane 1 never issued past the spin");
  if (!c.ok) return;
  unsigned picks = 0;
  for (const Sent &s : h.sent) picks += s.i.d_cycle > t && s.i.d_cycle < sh->i.d_cycle && s.i.group == 0x1u;
  // The checkpoint's pointer is past lane 1, so r wraps to lane 0: its
  // first pick holds r and restarts the count; then the count's picks.
  const unsigned want = 1 + (h.cfg.fair_ccv_sim ? h.cfg.fair_n - 1 : h.cfg.fair_n);
  c.expect(picks == want, "%u of lane 0's picks before lane 1's, expected %u", picks, want);
  const uint64_t d = h.lastD(0x1u, sh->i.d_cycle);
  c.expect(sh->i.d_cycle == d + 1 + kFairEmpty, "lane 0 last at D %llu, lane 1 at %llu",
           (unsigned long long)d, (unsigned long long)sh->i.d_cycle);
  c.expect(h.bins["fair_switch"] >= 1, "no override binned");
}

/// A ret stops its group until its redirect (F5); the other group issues
/// meanwhile, P waiting a cycle past the stale tree (FI-16 (b)). The
/// redirect restores the checkpoint: lane 0 at the return address.
void tRetStop(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x160000);
  a.alu(1);
  const uint64_t br = a.braPred(0x160020);
  a.alu(10);
  const uint64_t rt = a.ret();
  a.alu(11);                         // past the ret: never for lane 0
  a.exit();
  a.padTo(0x160020);
  const uint64_t B = a.alu(20);      // lane 1
  for (unsigned k = 0; k != 6; ++k) a.alu(21 + k);
  a.exit();
  a.padTo(0x160060);
  const uint64_t C = a.alu(70);      // the return address
  a.exit();
  h.load(a);
  const uint64_t t = splitAt(c, h, a, br, B);
  if (!t) return;
  // The warm-up run before the split resolved its own ret: count from here.
  const uint64_t ind0 = h.bins["ind_resolved"], mis0 = h.bins["mispredict_ind"], jmp0 = h.bins["jump_resolved"];
  const Sent *sr = h.runUntil(rt, t + 2);
  c.expect(sr && sr->i.kind == Kind::Ret && sr->i.group == 0x1u, "lane 0's ret was not fetched");
  if (!c.ok) return;
  const Sent *sb = h.runUntil(B, t + 2);
  c.expect(sb && sb->i.group == 0x2u, "lane 1 did not issue behind the ret");
  if (!c.ok) return;
  c.expect(sb->i.d_cycle == sr->i.d_cycle + kStaleToP + kPToD, "the ret at D %llu, lane 1 at %llu",
           (unsigned long long)sr->i.d_cycle, (unsigned long long)sb->i.d_cycle);
  const uint64_t tr = h.now + 2;
  h.redirect(tr, 1, 2, sr->i.ckpt, C, 2, 0x1u);
  h.run(80);
  c.clean(h);
  for (const Sent &s : h.sent)
    if (s.at > sr->at && s.at <= tr + 1 && (s.i.group & 0x1u))
      c.expect(false, "lane 0 issued %llx before its ret's redirect", (unsigned long long)s.i.pc);
  const Sent *sc = h.firstAt(C, tr + 2);
  c.expect(sc && sc->i.group == 0x1u, "lane 0 did not resume at the return address");
  c.expect(h.sent.back().i.final_exit, "the warp did not finish");
  // F17 (7), FET rev 152: the ret's resolution is ind_resolved and, with no
  // predicted target, mispredict_ind; neither jump nor branch counts it.
  const unsigned long long di = h.bins["ind_resolved"] - ind0, dm = h.bins["mispredict_ind"] - mis0,
                           dj = h.bins["jump_resolved"] - jmp0;
  c.expect(di == 1 && dm == 1 && dj == 0, "ind_resolved +%llu (1), mispredict_ind +%llu (1), jump_resolved +%llu (0)",
           di, dm, dj);
}

/// A diverged barrier wait parks its group (F8), unmarked; a SYU release
/// clears it in the current state and the live checkpoints, so a later
/// redirect does not park it again; a stray release is dropped.
void tBarPark(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x170000);
  a.alu(1);
  const uint64_t br = a.braPred(0x170020);
  const uint64_t w = a.barWait();    // lane 0
  const uint64_t after = a.alu(10);
  a.exit();
  a.padTo(0x170020);
  a.alu(20);                         // lane 1
  const uint64_t br2 = a.braPred(0x170040);
  for (unsigned k = 0; k != 4; ++k) a.alu(21 + k);
  a.exit();
  a.padTo(0x170040);
  const uint64_t Z = a.alu(40);
  a.exit();
  h.load(a);
  const uint64_t t = splitAt(c, h, a, br, 0x170020);
  if (!t) return;
  const Sent *sw = h.runUntil(w, t + 2);
  c.expect(sw && sw->i.group == 0x1u && !sw->i.all_waiting, "the diverged wait is %s",
           sw ? "marked" : "not fetched");
  const Sent *sb = h.runUntil(br2, t + 2);
  c.expect(sb && sb->i.group == 0x2u, "lane 1's branch was not fetched");
  if (!c.ok) return;
  c.expect(!h.firstAt(after, t + 2), "lane 0 ran past its parked wait");
  const uint64_t tr = h.now;
  h.release(tr, 1, 0x2u);            // stray: lane 1 is not waiting
  h.release(tr + 1, 1, 0x1u);
  h.redirect(tr + 3, 1, 2, sb->i.ckpt, Z, 2, 0x2u);
  h.run(80);
  c.clean(h);
  c.expect(h.bins["release_stray"] == 1, "the stray release was not dropped");
  const Sent *sa = h.firstAt(after, tr + 2);
  c.expect(sa && sa->i.group == 0x1u, "lane 0 never ran after its release and the redirect");
  c.expect(h.sent.back().i.final_exit, "the warp did not finish");
}

/// A timed wait always parks (F8). A park that leaves every live lane
/// waiting is idle: all_waiting with final_exit (F15 (21) (a), FA-30); its
/// release at t is P's at t+2 (F14 (5)).
void tTimedWait(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x180000);
  a.alu(1);
  const uint64_t w = a.nanowait();
  const uint64_t after = a.alu(2);
  a.exit();
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.bins.clear();   // the warming warp parked at the wait too
  h.launch(t0, 1, 2, a.base, 0x3u);
  const Sent *sw = h.runUntil(w, t0);
  c.expect(sw && sw->i.all_waiting && sw->i.final_exit, "the idle timed wait is %s",
           sw ? "not marked all_waiting with final_exit (FA-30)" : "not fetched");
  c.expect(h.bins["fet_park_idle"] == 1, "%llu idle parks marked, expected 1",
           (unsigned long long)h.bins["fet_park_idle"]);
  h.run(30);
  c.expect(!h.firstAt(after, t0), "the warp ran past its timed wait");
  const uint64_t tr = h.now;
  h.release(tr, 1, 0x3u);
  h.run(30);
  c.clean(h);
  const Sent *sa = h.firstAt(after, tr + 2);
  c.expect(sa && sa->i.d_cycle == tr + kReleaseToP + kPToD, "released at %llu, the next at D %llu",
           (unsigned long long)tr, (unsigned long long)(sa ? sa->i.d_cycle : 0));
}

/// A warp in a loop of `n` ALU ops and a jump back.
uint64_t loop(Asm &a, unsigned n, unsigned tag) {
  const uint64_t top = a.pc();
  for (unsigned k = 0; k != n; ++k) a.alu(tag + k);
  return a.bra(top);
}

/// The kill (F14 (1)): kill_valid at t, D issues in no slot at t+1, the
/// unkilled slot issues again at t+2, the killed warp never again; the ack
/// from its flop the cycle after the killed warp's notice, within
/// CCV_FET_KILL_ACK_BOUND; and nothing from OOE for the warp after it.
void tKill(Ctx &c) {
  for (unsigned late = 0; late != 2; ++late) {
    Harness h(c.cfg());
    Asm a(0x200000);
    loop(a, 12, 0x10);
    Asm b(0x201000);
    loop(b, 12, 0x40);
    h.load(a);
    h.load(b);
    warm(h, a.base, a.pc());
    const uint64_t t0 = warm(h, b.base, b.pc());
    h.free_jumps = 40;   // a checkpoint live at the kill: the ack waits on the notice
    h.launch(t0, 1, 1, a.base);
    h.launch(t0 + 1, 2, 2, b.base);
    h.runTo(t0 + 40);
    const uint64_t tk = h.now;
    h.kill(tk, 1u << 1);
    // OOE's notice: at its bound, or past it.
    const uint64_t tn = tk + (late ? kKillAckBound + 1 : 4);
    h.at(tn, [&h](In &) { h.quiet |= 1u << 1; });
    h.notice(tn, 1, 5);
    h.run(30);
    if (late) {
      c.expect(!h.fails.empty() && h.fails.front().find("KILL_ACK_BOUND") != std::string::npos,
               "a notice past the bound: %s", h.fails.empty() ? "no failure" : h.fails.front().c_str());
      continue;
    }
    c.clean(h);
    bool at1 = false, after = false, w2 = false;
    for (const Sent &s : h.sent) {
      at1 = at1 || s.i.d_cycle == tk + 1;
      after = after || (s.i.warp == 1 && s.i.d_cycle > tk);
      w2 = w2 || (s.i.warp == 2 && s.i.d_cycle == tk + 2);
    }
    c.expect(!at1, "D issued at t+1 of the kill (kill_valid's flop)");
    c.expect(!after, "the killed warp issued after the kill");
    c.expect(w2, "the unkilled warp did not issue again at t+2");
    c.expect(h.ack_at == tn + 1, "kill at %llu, notice at %llu: the ack at %llu, expected %llu",
             (unsigned long long)tk, (unsigned long long)tn, (unsigned long long)h.ack_at,
             (unsigned long long)(tn + 1));
    // Nothing at all after the kill's notice until relaunch (F13, OA 692):
    // a credit return, a redirect and a rewind beat, each refused.
    h.credit(h.now, 1, 1);
    h.run(2);
    c.expect(!h.fails.empty(), "a credit return after the kill's notice was taken");
    h.fails.clear();
    h.redirect(h.now, 1, 1, 0, a.base, 6, 0x1u);
    h.run(2);
    c.expect(!h.fails.empty(), "a redirect after the kill's notice was taken");
    h.fails.clear();
    h.beat(h.now, 1, 0x1u, a.base);
    h.run(2);
    c.expect(!h.fails.empty(), "a rewind beat after the kill's notice was taken");
  }
}

/// F13's same-cycle pairings (M0 item 4): each pairing of the priority list
/// that can share a cycle, run twice, with the pairing and with only its
/// second event, so the outcome of the first event's priority is exact:
///  kill_redirect: a redirect for the warp killed that cycle is dropped
///                 (a killed slot issues nothing: control kill-issue);
///  kill_notice:   another warp's demotion notice goes on, and migrates once;
///  kill_relaunch: a launch into another slot starts at its own latency;
///  kill_fill:     another warp's fill loads at its own latency;
///  redirect_relaunch: both at their own latencies;
///  fill_relaunch: a fill landing as its slot is relaunched loads nothing
///                 (the generation bit), and the new warp fetches anew.
/// A kill with an issue cannot share a cycle: D issues in no slot on
/// kill_valid's flop (control kill-issue).
void tPairs(Ctx &c) {
  // The first instruction of `warp` at pc sent after t, or 0.
  auto firstOf = [](const Harness &h, unsigned warp, uint64_t pc, uint64_t t) -> uint64_t {
    for (const Sent &s : h.sent)
      if (s.i.warp == warp && s.i.pc == pc && s.at > t) return s.at;
    return 0;
  };
  // kill with a redirect, a demotion notice, a launch: warps 1 and 2 run
  // warm loops; warp 1 is killed (its mask lands at T) unless `base`.
  for (unsigned kind = 0; kind != 3; ++kind)
    for (unsigned base = 0; base != 2; ++base) {
      Harness h(c.cfg());
      Asm a(0x240000);
      loop(a, 12, 0x10);
      Asm b(0x241000);
      loop(b, 12, 0x40);
      Asm d(0x242000);
      for (unsigned k = 0; k != 6; ++k) d.alu(k);
      d.exit();
      h.load(a);
      h.load(b);
      h.load(d);
      warm(h, a.base, a.pc());
      warm(h, b.base, b.pc());
      const uint64_t t0 = warm(h, d.base, d.pc());
      h.free_jumps = 40;
      h.launch(t0, 1, 1, a.base);
      h.launch(t0 + 1, 2, 2, b.base);
      h.runTo(t0 + 40);
      const uint64_t T = h.now + 1;
      if (!base) {
        h.kill(T - 1, 1u << 1);
        h.at(T + 3, [&h](In &) { h.quiet |= 1u << 1; });
        h.notice(T + 3, 1, 5);
      }
      unsigned ck = 0;
      for (const Sent &s : h.sent)
        if (s.i.warp == 1 && s.i.kind == Kind::Jump) ck = s.i.ckpt;
      if (kind == 0) {
        h.redirect(T, 1, 1, ck, a.base, 6);
      } else if (kind == 1) {
        h.at(T, [&h](In &) { h.quiet |= 1u << 2; });
        h.notice(T, 2, 3);
        h.mig(T + 6, 2, 2, false);
      } else {
        h.launch(T, 3, 3, d.base);
      }
      h.runTo(T + 40);
      c.clean(h);
      if (!c.ok) return;
      static const char *const kBin[] = {"pair_kill_redirect", "pair_kill_notice", "pair_kill_relaunch"};
      c.expect(h.bins[kBin[kind]] == (base ? 0u : 1u), "%s: %llu", kBin[kind], (unsigned long long)h.bins[kBin[kind]]);
      if (kind == 0) {
        bool w1 = false;
        for (const Sent &s : h.sent) w1 = w1 || (s.i.warp == 1 && s.i.d_cycle >= T && s.i.epoch == 6 && !base);
        c.expect(!w1, "the redirect for the killed warp was taken");
        if (base) c.expect(firstOf(h, 1, a.base, T) == T + kRedirectLbHit, "the redirect alone: target at %llu, expected %llu",
                           (unsigned long long)firstOf(h, 1, a.base, T), (unsigned long long)(T + kRedirectLbHit));
      } else if (kind == 1) {
        bool w2 = false;
        for (const Sent &s : h.sent) w2 = w2 || (s.i.warp == 2 && s.i.d_cycle >= T);
        c.expect(!w2, "the demoting warp issued at or after its notice");
        c.expect(h.pca.size() == 1, "%zu ccv_fet_pca_mig sent", h.pca.size());
      } else {
        c.expect(firstOf(h, 3, d.base, T - 1) == T + kLaunchIcHit, "launch at %llu%s: first at %llu, expected %llu",
                 (unsigned long long)T, base ? "" : " with a kill", (unsigned long long)firstOf(h, 3, d.base, T - 1),
                 (unsigned long long)(T + kLaunchIcHit));
      }
      if (!base) c.expect(h.ack_at == T + 4, "the ack at %llu, expected %llu", (unsigned long long)h.ack_at,
                          (unsigned long long)(T + 4));
    }

  // kill with a fill: warp 2's cold fill lands at L, as warp 1's kill mask
  // does; warp 2's first instruction leaves as it does with no kill.
  uint64_t first[2] = {0, 0};
  for (unsigned base = 0; base != 2; ++base) {
    Harness h(c.cfg());
    Asm a(0x250000);
    loop(a, 12, 0x10);
    Asm b(0x258000);
    for (unsigned k = 0; k != 6; ++k) b.alu(k);
    b.exit();
    h.load(a);
    h.load(b);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.ifills.clear();   // the warming's own fills
    h.free_jumps = 40;
    h.launch(t0, 1, 1, a.base);
    h.launch(t0 + 1, 2, 2, b.base);
    h.runToFill(200);
    c.expect(h.ifills.size() == 1, "%zu fills out", h.ifills.size());
    if (!c.ok) return;
    const uint64_t L = h.ifills.back().first + h.fill_lat;
    if (!base) {
      h.kill(L - 1, 1u << 1);
      h.at(L + 3, [&h](In &) { h.quiet |= 1u << 1; });
      h.notice(L + 3, 1, 5);
    }
    h.runTo(L + 40);
    c.clean(h);
    c.expect(h.bins["pair_kill_fill"] == (base ? 0u : 1u), "pair_kill_fill: %llu", (unsigned long long)h.bins["pair_kill_fill"]);
    first[base] = firstOf(h, 2, b.base, 0);
  }
  c.expect(first[0] && first[0] == first[1], "a fill with a kill: warp 2 first at %llu, %llu with no kill",
           (unsigned long long)first[0], (unsigned long long)first[1]);

  // redirect with a launch: each at its own latency.
  for (unsigned both = 0; both != 2; ++both) {
    Harness h(c.cfg());
    Asm a(0x260000);
    loop(a, 12, 0x10);
    Asm d(0x262000);
    for (unsigned k = 0; k != 6; ++k) d.alu(k);
    d.exit();
    h.load(a);
    h.load(d);
    warm(h, a.base, a.pc());
    const uint64_t t0 = warm(h, d.base, d.pc());
    h.free_jumps = 40;
    h.launch(t0, 1, 1, a.base);
    h.runTo(t0 + 40);
    const uint64_t T = h.now + 1;
    unsigned ck = 0;
    for (const Sent &s : h.sent)
      if (s.i.warp == 1 && s.i.kind == Kind::Jump) ck = s.i.ckpt;
    h.redirect(T, 1, 1, ck, a.base, 6);
    if (both) h.launch(T, 3, 3, d.base);
    h.runTo(T + 40);
    c.clean(h);
    c.expect(h.bins["pair_redirect_relaunch"] == both, "pair_redirect_relaunch: %llu",
             (unsigned long long)h.bins["pair_redirect_relaunch"]);
    uint64_t tr = 0;
    for (const Sent &s : h.sent)
      if (!tr && s.i.warp == 1 && s.i.pc == a.base && s.i.epoch == 6) tr = s.at;
    c.expect(tr == T + kRedirectLbHit, "redirect at %llu%s: target at %llu, expected %llu", (unsigned long long)T,
             both ? " with a launch" : "", (unsigned long long)tr, (unsigned long long)(T + kRedirectLbHit));
    if (both)
      c.expect(firstOf(h, 3, d.base, T - 1) == T + kLaunchIcHit, "launch with a redirect: first at %llu, expected %llu",
               (unsigned long long)firstOf(h, 3, d.base, T - 1), (unsigned long long)(T + kLaunchIcHit));
  }

  // A fill landing as its slot is relaunched: stale under the generation
  // bit, so it loads nothing; the new warp fetches the line itself.
  {
    Harness h(c.cfg());
    Asm a(0x270000);
    for (unsigned k = 0; k != 4; ++k) a.alu(k);
    a.exit();
    h.load(a);
    h.launch(0, 0, 0, a.base);
    h.runToFill();
    c.expect(h.ifills.size() == 1, "%zu fills out", h.ifills.size());
    if (!c.ok) return;
    const uint64_t L = h.ifills.back().first + h.fill_lat;
    h.kill(h.now, 1u);
    h.launch(L, 1, 0, a.base);
    h.runTo(L + 60);
    c.clean(h);
    c.expect(h.bins["pair_fill_relaunch"] == 1, "pair_fill_relaunch: %llu", (unsigned long long)h.bins["pair_fill_relaunch"]);
    c.expect(h.bins["fill_stale_gen"] == 1, "the fill landing with the relaunch was not refused (%llu)",
             (unsigned long long)h.bins["fill_stale_gen"]);
    const Sent *s = h.firstAt(a.base);
    c.expect(s && s->i.warp == 1 && s->at > L + kFillToUse + 1, "the relaunched warp's first at %llu (fill at %llu)",
             (unsigned long long)(s ? s->at : 0), (unsigned long long)L);
  }
}

/// Credit conservation (F13): a warp that exits leaves its slot with every
/// credit back, checked when the slot is reused. OOE returns all; then it
/// holds one back, and the next launch into the slot fails.
void tConserve(Ctx &c) {
  for (unsigned hold = 0; hold != 2; ++hold) {
    Harness h(c.cfg());
    Asm a(0x230000);
    for (unsigned k = 0; k != 6; ++k) a.alu(k);
    a.exit();
    Asm b(0x231000);
    b.alu(1);
    b.exit();
    h.load(a);
    h.load(b);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.launch(t0, 1, 2, a.base);
    if (hold) {
      // OOE keeps one credit of the first instruction it gets.
      bool kept = false;
      h.auto_credits = false;
      for (unsigned k = 0; k != 60; ++k) {
        const size_t n0 = h.sent.size();
        h.step();
        for (size_t i = n0; i != h.sent.size(); ++i) {
          unsigned n = h.sent[i].i.slots;
          if (!kept && n) { --n; kept = true; }
          if (n) h.credit(h.now + 1, 2, n);
        }
      }
    } else {
      h.run(60);
    }
    h.launch(h.now + 1, 2, 2, b.base);
    h.run(40);
    if (hold) {
      c.expect(!h.fails.empty() && h.fails.front().find("conservation") != std::string::npos,
               "a launch over a slot one credit short: %s", h.fails.empty() ? "no failure" : h.fails.front().c_str());
      continue;
    }
    c.clean(h);
    c.expect(h.bins["credits_conserved"] == 1, "%llu launches found the credits full",
             (unsigned long long)h.bins["credits_conserved"]);
  }
}

/// Conservation at the end of a run (FI-25): a warp that exits with every
/// credit back leaves the block clean; one that leaves a credit with OOE
/// fails the end-of-run check, and a run stopped at the cap checks nothing.
void tEndConserve(Ctx &c) {
  for (unsigned hold = 0; hold != 2; ++hold) {
    Harness h(c.cfg());
    Asm a(0x232000);
    for (unsigned k = 0; k != 4; ++k) a.alu(k);
    a.exit();
    h.load(a);
    h.launch(warm(h, a.base, a.pc()), 1, 2, a.base);
    if (hold) {
      bool kept = false;
      h.auto_credits = false;
      for (unsigned k = 0; k != 60; ++k) {
        const size_t n0 = h.sent.size();
        h.step();
        for (size_t i = n0; i != h.sent.size(); ++i) {
          unsigned n = h.sent[i].i.slots;
          if (!kept && n) { --n; kept = true; }
          if (n) h.credit(h.now + 1, 2, n);
        }
      }
    } else {
      h.run(60);
    }
    h.core.endCheck(false);
    c.expect(h.fails.empty(), "a run stopped at the cap checked: %s", h.fails.empty() ? "" : h.fails.front().c_str());
    h.core.endCheck(true);
    if (hold) {
      c.expect(!h.fails.empty() && h.fails.front().find("end of the run") != std::string::npos,
               "a run that ends one credit short: %s", h.fails.empty() ? "no failure" : h.fails.front().c_str());
      continue;
    }
    c.clean(h);
    c.expect(h.bins["end_conserved"] == 1, "end_conserved %llu", (unsigned long long)h.bins["end_conserved"]);
  }
}

/// A demotion (F4): the notice stops the stream before D; the beats set
/// their lanes' PCs; direction 0 waits for the credits to be full, then
/// ccv_fet_pca_mig leaves from its flop with the beats' PCs, every lane
/// live, the counter at N.
void tDemote(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x210000);
  const uint64_t top = a.pc();
  loop(a, 16, 0x20);
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.free_jumps = 3;
  h.launch(t0, 1, 2, a.base);
  h.at(t0 + 20, [&h](In &) { h.auto_credits = false; });   // OOE's walk holds the credits
  h.runTo(t0 + 30);
  const uint64_t tn = h.now;
  h.quiet |= 1u << 2;
  h.notice(tn, 1, 3);
  const uint64_t p1 = top + 8, p2 = top + 4;
  h.beat(tn + 3, 1, 0x0000ffffu, p1);
  h.beat(tn + 4, 1, 0xffff0000u, p2);
  h.mig(tn + 6, 1, 2, false);
  h.runTo(tn + 2);
  const int owed = int(h.cfg.decq_max) - h.core.credits(2);
  c.expect(owed > 0, "no credits out at the demotion (%d)", owed);
  const uint64_t tc = tn + 10;
  h.credit(tc, 2, unsigned(owed));
  h.run(20);
  c.clean(h);
  bool after = false;
  for (const Sent &s : h.sent) after = after || s.i.d_cycle >= tn;
  c.expect(!after, "D issued at or after the demotion's notice");
  c.expect(h.pca.size() == 1, "%zu ccv_fet_pca_mig sent", h.pca.size());
  if (h.pca.size() != 1) return;
  const MigState &m = h.pca[0].second;
  c.expect(h.pca[0].first == tc + 1, "credits full at %llu: the migration at %llu, expected %llu",
           (unsigned long long)tc, (unsigned long long)h.pca[0].first, (unsigned long long)(tc + 1));
  for (unsigned l = 0; l != 32; ++l)
    c.expect(m.pc[l] == (l < 16 ? p1 : p2), "lane %u migrates at %llx", l, (unsigned long long)m.pc[l]);
  c.expect(m.live == ~0u && m.cnt == h.cfg.fair_n && (m.live >> m.ptr & 1u), "live %08x cnt %u ptr %u",
           m.live, m.cnt, m.ptr);
  c.expect(!h.core.migsOwed(), "a direction 0 owes its migration");
}

/// The beats' forms (TI-40, OA 226): a held beat steps back over the wait;
/// an own_pc beat takes FET's own PC less the wait and must name one group;
/// no lane in two beats; no checkpoint free after the notice (F13).
void tBeats(Ctx &c) {
  for (unsigned v = 0; v != 4; ++v) {
    Harness h(c.cfg());
    Asm a(0x220000);
    loop(a, 16, 0x30);
    h.load(a);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.free_jumps = v == 3 ? 40 : 3;
    h.launch(t0, 1, 2, a.base);
    h.runTo(t0 + 30);
    const uint64_t tn = h.now;
    h.quiet |= 1u << 2;
    h.notice(tn, 1, 3);
    h.runTo(tn + 2);
    const uint64_t own = h.core.lanePc(2, 0);
    if (v == 3) {
      const uint32_t live = h.core.ckptLive(2);
      c.expect(live != 0, "no checkpoint live at the demotion");
      h.at(h.now, [live, &h](In &in) { in.ckpt_free = uint64_t(live) << (2 * h.cfg.ckpts); });
      h.run(4);
      c.expect(!h.fails.empty() && h.fails.front().find("demotion notice") != std::string::npos,
               "a free after the demotion's notice: %s", h.fails.empty() ? "taken" : h.fails.front().c_str());
      continue;
    }
    const uint64_t tgt = a.base + 0x20;
    if (v == 0) {
      h.beat(tn + 3, 1, 0x000000ffu, tgt, true, true);   // held, 4 bytes
      h.beat(tn + 4, 1, 0xffffff00u, 0, true, false, true);   // own_pc, 2 bytes: one group
    } else if (v == 1) {
      h.beat(tn + 3, 1, 0x1u, tgt);
      h.beat(tn + 4, 1, 0x3u, tgt);   // lane 0 again
    } else {
      h.beat(tn + 3, 1, 0x1u, 0, true, false, true);   // own_pc naming part of a group
    }
    h.mig(tn + 6, 1, 2, false);
    h.run(20);
    if (v == 1) {
      c.expect(!h.fails.empty() && h.fails.front().find("two beats") != std::string::npos,
               "a lane in two beats: %s", h.fails.empty() ? "taken" : h.fails.front().c_str());
      continue;
    }
    if (v == 2) {
      c.expect(!h.fails.empty() && h.fails.front().find("not one group") != std::string::npos,
               "an own_pc beat over part of a group: %s", h.fails.empty() ? "taken" : h.fails.front().c_str());
      continue;
    }
    c.clean(h);
    c.expect(h.pca.size() == 1, "%zu migrations", h.pca.size());
    if (h.pca.empty()) return;
    const MigState &m = h.pca[0].second;
    c.expect(m.pc[0] == tgt - 4 && m.pc[7] == tgt - 4, "a held beat's lanes at %llx, expected %llx",
             (unsigned long long)m.pc[0], (unsigned long long)(tgt - 4));
    c.expect(m.pc[8] == own - 2 && m.pc[31] == own - 2, "an own_pc beat's lanes at %llx, expected %llx",
             (unsigned long long)m.pc[8], (unsigned long long)(own - 2));
  }
}

/// A timed waiter at a demotion goes back to its wait (F4 step 3); a SYU
/// release after the warp left is dropped and binned.
void tDemoteTimed(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x230000);
  a.alu(1);
  const uint64_t w = a.nanowait();
  a.alu(2);
  a.exit();
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.launch(t0, 1, 2, a.base, 0x3u);
  c.expect(h.runUntil(w, t0) != nullptr, "the wait was not fetched");
  h.run(10);
  const uint64_t tn = h.now;
  h.notice(tn, 1, 3);
  h.mig(tn + 4, 1, 2, false);
  h.release(tn + 12, 1, 0x3u);
  h.run(20);
  c.clean(h);
  c.expect(h.pca.size() == 1, "%zu migrations", h.pca.size());
  if (h.pca.empty()) return;
  const MigState &m = h.pca[0].second;
  c.expect(m.pc[0] == w && m.pc[1] == w, "the timed waiters migrate at %llx, %llx; the wait is at %llx",
           (unsigned long long)m.pc[0], (unsigned long long)m.pc[1], (unsigned long long)w);
  c.expect(h.bins["rel_after_demotion"] == 1, "the late release was not dropped");
}

/// A restore: direction 1 names the slot, ccv_pca_fet_mig's PCs land, and
/// the first instruction leaves at t+7 on an I-cache hit (F13), lane r's
/// group first. Stray restores and PCs are dropped (AR 492).
void tRestore(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x240000);
  const uint64_t top = a.pc();
  loop(a, 16, 0x50);
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.free_jumps = 3;
  h.launch(t0, 1, 2, a.base);
  h.runTo(t0 + 30);
  const uint64_t tn = h.now;
  h.quiet |= 1u << 2;
  h.notice(tn, 1, 3);
  h.beat(tn + 3, 1, 0x0000ffffu, top + 8);
  h.beat(tn + 4, 1, 0xffff0000u, top + 4);
  h.mig(tn + 6, 1, 2, false);
  h.run(20);
  c.expect(h.pca.size() == 1, "%zu migrations", h.pca.size());
  if (h.pca.empty()) return;
  MigState m = h.pca[0].second;
  m.ptr = 20;   // r in the upper group
  const uint64_t tr = h.now;
  h.mig(tr, 9, 1, true);   // never parked: dropped
  h.mig(tr + 1, 1, 0, true);
  h.pcaIn(tr + 3, m);
  MigState stray = m;
  stray.warp = 9;
  h.pcaIn(tr + 4, stray);
  h.sent.clear();
  h.quiet = 0;
  h.run(30);
  c.clean(h);
  const Sent *s = h.sent.empty() ? nullptr : &h.sent.front();
  c.expect(s && s->i.warp == 1 && s->at == tr + 3 + kRestoreIcHit,
           "restored at %llu: the first instruction at %llu, expected %llu", (unsigned long long)(tr + 3),
           (unsigned long long)(s ? s->at : 0), (unsigned long long)(tr + 3 + kRestoreIcHit));
  c.expect(s && s->i.pc == top + 4 && (s->i.group >> 20 & 1u), "the first pick is %llx for %08x, not lane r's",
           (unsigned long long)(s ? s->i.pc : 0), s ? s->i.group : 0u);
  c.expect(h.bins["mig_restore_stray"] == 1 && h.bins["pca_stray"] == 1, "strays not dropped (%llu, %llu)",
           (unsigned long long)h.bins["mig_restore_stray"], (unsigned long long)h.bins["pca_stray"]);
}

/// A kill overtakes a demotion waiting on its credits: no ccv_fet_pca_mig
/// (AR 490), and the warp's later restore is dropped.
void tKillDemoting(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x250000);
  loop(a, 16, 0x60);
  h.load(a);
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.free_jumps = 3;
  h.launch(t0, 1, 2, a.base);
  h.at(t0 + 20, [&h](In &) { h.auto_credits = false; });
  h.runTo(t0 + 30);
  const uint64_t tn = h.now;
  h.quiet |= 1u << 2;
  h.notice(tn, 1, 3);
  h.mig(tn + 4, 1, 2, false);
  h.kill(tn + 8, 1u << 1);
  h.notice(tn + 13, 1, 4);   // the kill's notice: the counter set full
  h.mig(tn + 16, 1, 0, true);
  h.run(30);
  c.clean(h);
  c.expect(h.pca.empty(), "a killed warp's demotion sent its migration");
  c.expect(!h.core.migsOwed(), "the cancelled migration is still owed");
  c.expect(h.ack_at == tn + 14, "the ack at %llu, expected %llu", (unsigned long long)h.ack_at,
           (unsigned long long)(tn + 14));
  c.expect(h.bins["mig_drop_killed"] == 1, "the killed warp's restore was taken");
}

/// The invalidate (F9): with nothing out, inval_done the cycle after; a
/// fill out at the invalidate is poisoned, so inval_done waits for it and
/// its line never installs.
void tInval(Ctx &c) {
  {
    Harness h(c.cfg());
    Asm a(0x260000);
    for (unsigned k = 0; k != 6; ++k) a.alu(k);
    a.exit();
    h.load(a);
    const uint64_t t0 = warm(h, a.base, a.pc());
    h.inval(t0);
    h.launch(t0 + 4, 1, 1, a.base);
    const size_t f0 = h.ifills.size(), w0 = h.walks.size();
    h.run(200);
    c.clean(h);
    c.expect(h.inval_done.size() == 1 && h.inval_done[0] == t0 + 1, "inval_done at %llu, expected %llu",
             (unsigned long long)(h.inval_done.empty() ? 0 : h.inval_done[0]), (unsigned long long)(t0 + 1));
    c.expect(h.ifills.size() > f0 && h.walks.size() > w0, "a warm line hit after the invalidate");
  }
  {
    Harness h(c.cfg());
    Asm a(0x270000);
    for (unsigned k = 0; k != 6; ++k) a.alu(k);
    a.exit();
    h.load(a);
    h.launch(0, 1, 0, a.base);
    while (h.ifills.empty() && h.now < 100) h.step();
    const uint64_t tl = h.ifills[0].first + h.fill_lat;   // the fill lands
    h.kill(h.now, 1u << 1);
    h.inval(h.now + 4);
    h.launch(tl + 4, 2, 0, a.base);
    h.run(200);
    c.clean(h);
    c.expect(h.inval_done.size() == 1 && h.inval_done[0] == tl + 1, "inval_done at %llu; the fill landed at %llu",
             (unsigned long long)(h.inval_done.empty() ? 0 : h.inval_done[0]), (unsigned long long)tl);
    c.expect(h.ifills.size() == 2, "%zu fills: the poisoned line installed", h.ifills.size());
  }
}

// ---- F7: F-FETCH ---------------------------------------------------------------
/// Every fault the run sent: one each, at pc, for lanes g, and nothing of
/// the warp after it but faults.
void expectFault(Ctx &c, const Harness &h, uint64_t pc, uint32_t g, const char *bin_name, uint64_t t0 = 0) {
  unsigned n = 0;
  for (const Sent &s : h.sent) {
    if (s.at < t0) continue;
    if (s.i.fault) {
      ++n;
      c.expect(s.i.pc == pc && s.i.group == g, "a fault at %llx for %08x, expected %llx for %08x",
               (unsigned long long)s.i.pc, s.i.group, (unsigned long long)pc, g);
    } else if (n) {
      c.expect(false, "pc %llx sent after the warp's fault", (unsigned long long)s.i.pc);
    } else {
      c.expect(s.i.pc < pc || s.i.pc >= pc + 0x100000000ull || s.i.pc + 2 * (s.i.len_code + 1) <= pc,
               "pc %llx sent for lanes %08x where it faults", (unsigned long long)s.i.pc, s.i.group);
    }
  }
  c.expect(n == 1, "%u faults sent, expected one (F15 (6): the group stops)", n);
  const auto b = h.bins.find(bin_name);
  const uint64_t nb = b == h.bins.end() ? 0 : b->second;
  c.expect(nb == 1, "%llu %s, expected 1", (unsigned long long)nb, bin_name);
}

/// A page without execute (F7, FA-31 (2)): the instruction that needs its
/// bytes is F-FETCH at its own PC; its group stops.
void tFaultNoexec(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x2ffff0);
  for (unsigned k = 0; k != 4; ++k) a.alu(1 + k);
  const uint64_t fp = a.exit();   // on page 0x30
  h.load(a);
  h.noexec.insert(0x30);
  h.launch(0, 1, 2, a.base, 0x3u);
  h.run(200);
  c.clean(h);
  expectFault(c, h, fp, 0x3u, "f_fetch_noexec");
  c.expect(h.sent.size() == 5, "%zu sent, expected the 4 ALUs and the fault", h.sent.size());
}

/// code_bounds (F7, FA-31 (2)): an instruction whose start or end page is
/// outside [first, last] is F-FETCH at its PC, a straddle included.
void tFaultBounds(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x31fffa);
  a.alu(1);
  const uint64_t st = a.alu(2);   // 0x31fffe..0x320001: ends on page 0x32
  a.exit();
  h.load(a);
  h.bounds = uint64_t(0x31) << 32 | 0x31;   // page 0x31 only
  h.launch(0, 1, 2, a.base, 0x5u);
  h.run(200);
  c.clean(h);
  expectFault(c, h, st, 0x5u, "f_fetch_bounds");
  c.expect(h.sent.size() == 2, "%zu sent, expected one ALU and the fault", h.sent.size());
}

/// The image block (F7): the fall-through's carry out of PC >> W is F-FETCH
/// at the out-of-block address, VA[47:32] in instr.
void tFaultWindow(Ctx &c) {
  Harness h(c.cfg());
  const uint64_t edge = uint64_t(1) << h.cfg.pc_window;
  Asm a(edge - 8);
  a.alu(1);
  a.alu(2);
  Asm b(edge);
  b.alu(3);   // in the next block: must not be fetched
  b.exit();
  h.load(a);
  h.load(b);
  h.launch(0, 1, 2, a.base, 0x1u);
  h.run(200);
  c.clean(h);
  expectFault(c, h, edge, 0x1u, "f_fetch_window");
  c.expect(h.sent.size() == 3, "%zu sent, expected two ALUs and the fault", h.sent.size());
  for (const auto &w : h.walks)
    c.expect(w.second.vpage < edge >> h.cfg.page_shift, "a walk of page %llx, out of the block",
             (unsigned long long)w.second.vpage);
}

/// A jump out of the image block: the jump issues; F-FETCH at its target.
void tFaultJumpWindow(Ctx &c) {
  Harness h(c.cfg());
  const uint64_t edge = uint64_t(1) << h.cfg.pc_window;
  Asm a(edge - 0x40);
  a.alu(1);
  const uint64_t j = a.bra(edge + 0x10);
  a.exit();
  Asm b(edge + 0x10);
  b.alu(3);
  b.exit();
  h.load(a);
  h.load(b);
  h.free_jumps = 3;
  h.launch(0, 1, 2, a.base, 0x1u);
  h.run(200);
  c.clean(h);
  const Sent *sj = h.firstAt(j);
  c.expect(sj && sj->i.kind == Kind::Jump && !sj->i.fault, "the jump was not issued");
  expectFault(c, h, edge + 0x10, 0x1u, "f_fetch_window");
}

/// A fault on the wrong path (F15 (6)): stopped is checkpointed, so the
/// redirect to the branch undoes it and the group runs on at the target.
void tFaultWrongPath(Ctx &c) {
  Harness h(c.cfg());
  Asm a(0x33ffe8);
  a.alu(1);
  const uint64_t br = a.braPred(0x33ff00);   // its target, below
  a.padTo(0x340000);
  a.exit();   // the fall-through, on page 0x34: no execute
  Asm b(0x33ff00);
  const uint64_t tgt = b.alu(7);
  b.exit();
  h.load(a);
  h.load(b);
  h.noexec.insert(0x34);
  h.launch(0, 1, 2, a.base, 0x3u);
  const Sent *sf = nullptr;
  for (unsigned k = 0; k != 300 && !sf; ++k) {
    h.step();
    for (const Sent &s : h.sent)
      if (s.i.fault) sf = &s;
  }
  const Sent *sb = h.firstAt(br);
  c.expect(sb && sf && sf->i.pc == 0x340000, "the wrong path's fault was not sent");
  if (!c.ok) return;
  const uint64_t t = h.now + 2;
  h.redirect(t, 1, 2, sb->i.ckpt, tgt, 4, 0x3u);
  h.run(100);
  c.clean(h);
  const Sent *st = h.firstAt(tgt, t);
  c.expect(st && st->i.group == 0x3u && st->i.epoch == 4, "the redirect did not undo the fault's stop");
  c.expect(h.bins["f_fetch_noexec"] == 1, "%llu noexec faults", (unsigned long long)h.bins["f_fetch_noexec"]);
}


/// F18 end to end (FA-41): a nested loop under CCV_FET_PRED=f18, resolved
/// by the toy OOE. The right path resolves every control in program order;
/// the predictor learns the inner loop's exit by its history, so the
/// mispredicts fall to a few once warm; every byte sent is the image's.
void tF18Loop(Ctx &c) {
  using ull = unsigned long long;
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  cfg.l0 = 0;   // BP_LOOP's own pace: L0 (f18_l0) hides it
  Harness h(cfg);
  Asm a(0xc0000);
  a.alu(1);
  const uint64_t outer = a.alu(2);
  const uint64_t inner = a.alu(3);
  a.alu(4);
  const uint64_t ib = a.braPred(inner);
  a.alu(5);
  const uint64_t ob = a.braPred(outer);
  a.alu(6);
  a.exit();
  h.load(a);
  const unsigned kIn = 4, kOut = 60;
  h.outcome = [&](uint64_t pc, uint64_t n) { return pc == ib ? n % kIn != kIn - 1 : pc == ob ? n != kOut - 1 : false; };
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.trace.clear();
  h.execs.clear();
  h.bins.clear();
  h.launch(t0, 1, 2, a.base);
  h.run(6000);
  c.clean(h);
  c.expect(h.execs[ib] == kIn * kOut && h.execs[ob] == kOut, "resolved inner %llu (%u), outer %llu (%u)",
           (ull)h.execs[ib], kIn * kOut, (ull)h.execs[ob], kOut);
  c.expect(h.core.liveMask(2) == 0, "the warp did not exit");
  const ull mis = h.bins["mispredict_bwd"] + h.bins["mispredict_fwd"];
  c.expect(mis < 25, "mispredicts %llu of %llu branches", mis, (ull)h.bins["branch_resolved"]);
  // warm() ran under f18 too: the BTB lists both branches from the start.
  c.expect(h.bins["btb_hit"] >= h.bins["branch"] && h.bins["bp_lookup"] > 0, "btb_hit %llu of %llu, bp_lookup %llu",
           (ull)h.bins["btb_hit"], (ull)h.bins["branch"], (ull)h.bins["bp_lookup"]);
  // F18 (2): one warp's B looks up a block per BP_LOOP cycles, so a
  // one-block loop issues its top no faster than that (the taken bubble).
  std::map<uint64_t, unsigned> gaps;
  uint64_t last = 0;
  for (const Sent &s : h.sent)
    if (s.i.pc == inner) {
      if (last) ++gaps[s.i.d_cycle - last];
      last = s.i.d_cycle;
    }
  // Until the BTB lists the branch, D's BTFN restart paces it instead.
  uint64_t mode = 0;
  for (const auto &g : gaps)
    if (!mode || g.second > gaps[mode]) mode = g.first;
  c.expect(mode == cfg.bp_loop, "the inner loop's usual iteration is %llu cycles, BP_LOOP %u", (ull)mode, cfg.bp_loop);
  if (getenv("FET_F18_DUMP")) {
    for (const auto &b : h.bins) std::printf("  %s %llu\n", b.first.c_str(), (ull)b.second);
    for (const auto &g : gaps) std::printf("  gap %llu x%u\n", (ull)g.first, g.second);
  }
}


/// F18 microtest 1 (F18 (2), (14); FI-29): a two-instruction loop, one
/// short block, under L0. L0 gives the block at B0, so the loop issues an
/// iteration a cycle, not one per BP_LOOP; each hit's paired lookup
/// confirms it, or (at the exit, where D has issued the taken end before
/// B3 says not taken) L0's prediction stands. Controls l0-off (the loop
/// paces at BP_LOOP) and l0-override-off (B3 never overrides: the exit
/// test below, run on a block L0 gets wrong before D reaches it).
void tF18L0(Ctx &c) {
  using ull = unsigned long long;
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  Asm a(0x1d0000);
  a.alu(1);
  const uint64_t top = a.alu(2);
  const uint64_t lb = a.braPred(top);
  a.alu(3);
  a.exit();
  h.load(a);
  const uint64_t kN = 200;
  h.outcome = [=](uint64_t pc, uint64_t n) { return pc == lb ? n < kN - 1 : false; };
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.execs.clear();
  h.bins.clear();
  h.launch(t0, 1, 2, a.base);
  h.run(3000);
  c.clean(h);
  c.expect(h.execs[lb] == kN, "the loop resolved %llu times (%llu)", (ull)h.execs[lb], (ull)kN);
  c.expect(h.core.liveMask(2) == 0, "the warp did not exit");
  std::map<uint64_t, unsigned> gaps;
  uint64_t last = 0;
  for (const Sent &s : h.sent)
    if (s.i.pc == top) {
      if (last) ++gaps[s.i.d_cycle - last];
      last = s.i.d_cycle;
    }
  uint64_t mode = 0;
  for (const auto &g : gaps)
    if (!mode || g.second > gaps[mode]) mode = g.first;
  c.expect(mode == 1, "the loop's usual iteration is %llu cycles under L0 (1; BP_LOOP %u)", (ull)mode, cfg.bp_loop);
  const ull hit = h.bins["l0_hit"], conf = h.bins["l0_confirm"], st = h.bins["l0_stand"], ov = h.bins["l0_override"];
  c.expect(hit + 10 >= kN && conf + 10 >= kN, "l0_hit %llu, l0_confirm %llu of %llu iterations", hit, conf, (ull)kN);
  const ull mis = h.bins["mispredict_bwd"] + h.bins["mispredict_fwd"];
  c.expect(mis <= 2, "%llu mispredicts", mis);
  if (getenv("FET_F18_DUMP"))
    std::printf("  l0: hit %llu confirm %llu stand %llu override %llu mis %llu ckpt_full %llu ftq_full %llu lookups %llu\n", hit, conf, st, ov, mis, (ull)h.bins["ckpt_full"], (ull)h.bins["ftq_full"],
                (ull)h.bins["bp_lookup"]);
  for (const auto &g : gaps)
    if (getenv("FET_F18_DUMP")) std::printf("  gap %llu x%u\n", (ull)g.first, g.second);
}

/// F18 microtest 1, the override (F18 (14), FI-29 (2)): a block whose end
/// alternates (a branch after six ALUs, taken every other iteration). TAGE
/// learns it; L0, holding the last B3 result, is wrong every time, and D
/// cannot reach the branch before B3 (two issues a cycle), so B3 overrides
/// and the mispredicts stay few. Control l0-override-off: L0 stands.
void tF18L0Over(Ctx &c) {
  using ull = unsigned long long;
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  Asm a(0x1e0000);
  const uint64_t top = a.alu(1);
  for (unsigned k = 2; k != 7; ++k) a.alu(k);
  const uint64_t xb = a.braPred(0x1e001c);
  const uint64_t lb = a.braPred(top);
  a.exit();
  h.load(a);
  const uint64_t kN = 120;
  h.outcome = [=](uint64_t pc, uint64_t n) { return pc == xb ? n % 2 == 0 : pc == lb ? n < kN - 1 : false; };
  const uint64_t t0 = warm(h, a.base, a.pc());
  h.sent.clear();
  h.execs.clear();
  h.bins.clear();
  h.launch(t0, 1, 2, top);
  h.run(8000);
  c.clean(h);
  c.expect(h.execs[lb] == kN && h.execs[xb] == kN, "resolved xb %llu, lb %llu (%llu)", (ull)h.execs[xb],
           (ull)h.execs[lb], (ull)kN);
  c.expect(h.core.liveMask(2) == 0, "the warp did not exit");
  const ull ov = h.bins["l0_override"], st = h.bins["l0_stand"];
  const ull mis = h.bins["mispredict_bwd"] + h.bins["mispredict_fwd"];
  c.expect(ov * 2 >= kN, "l0_override %llu of %llu iterations", ov, (ull)kN);
  c.expect(mis * 4 <= kN, "%llu mispredicts in %llu iterations", mis, (ull)kN);
  if (getenv("FET_F18_DUMP"))
    std::printf("  l0 over: hit %llu confirm %llu stand %llu override %llu mis %llu cycles %llu\n",
                (ull)h.bins["l0_hit"], (ull)h.bins["l0_confirm"], st, ov, mis, (ull)h.now);
}

/// F18 microtest 2 (F18 (4)): a call chain deeper than the RAS, twice. Each
/// call pushes (D for an unlisted one, B once the BTB lists it), the two
/// oldest drop (ras_overflow), and the two outermost rets find the RAS
/// empty. Rets keep F5's stop until OOE's ptgt compare lands, so each ret's
/// target is checked at its redirect: the first pass's two outermost are
/// unlisted and wrong, the second pass's come from the BTB's held target
/// (AR 618). Controls ras-empty and ret-btb-plant (a wrong held target).
void tF18Ras(Ctx &c) {
  using ull = unsigned long long;
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  const unsigned kDepth = 10;
  Asm a(0xd0000);
  std::map<uint64_t, uint64_t> ret_to;
  a.alu(1);
  const uint64_t top = a.alu(2);
  auto fn = [](unsigned k) { return 0xd0100 + 0x40 * uint64_t(k); };
  a.call(fn(1));
  uint64_t back = a.pc();   // where f1's ret returns
  const uint64_t lb = a.braPred(top);
  a.alu(3);
  a.exit();
  for (unsigned k = 1; k <= kDepth; ++k) {
    a.padTo(fn(k));
    a.alu(100 + k);
    uint64_t inner = 0;
    if (k < kDepth) { a.call(fn(k + 1)); inner = a.pc(); }
    ret_to[a.ret()] = back;
    back = inner;
  }
  h.load(a);
  h.outcome = [&](uint64_t pc, uint64_t n) { return pc == lb ? n == 0 : false; };
  h.ret_to = [&](uint64_t pc) { return ret_to.count(pc) ? ret_to[pc] : 0; };
  h.launch(0, 1, 0, a.base);
  h.run(4000);
  c.clean(h);
  c.expect(h.execs[lb] == 2 && h.core.liveMask(0) == 0, "the chain ran %llu times (2) and exited: live %x",
           (ull)h.execs[lb], h.core.liveMask(0));
  // The first pass's two outermost rets find the RAS empty and are not
  // listed yet: D's fall-through, wrong. The second pass's are listed, and
  // the BTB's target (the first pass's) is right (ret_btb).
  c.expect(h.bins["ret_ras_ok"] == 2 * (kDepth - 2) && h.bins["ret_btb_ok"] == 2 && h.bins["ret_btb"] >= 2,
           "ret_ras_ok %llu (%u), ret_btb_ok %llu (2: the BTB's held targets), ret_btb %llu (2 or more: B's lookups)",
           (ull)h.bins["ret_ras_ok"], 2 * (kDepth - 2), (ull)h.bins["ret_btb_ok"], (ull)h.bins["ret_btb"]);
  c.expect(h.bins["ras_overflow"] == 4, "ras_overflow %llu (4)", (ull)h.bins["ras_overflow"]);
}

/// F18 microtest 4 (F18 (4)): a BTB false hit after the code changes. The
/// BTB lists a jump; the jump becomes a plain instruction (the image
/// rewritten, the I-cache invalidated); a new warp's block still predicts
/// it taken, D finds no jump there, invalidates the control slot and goes
/// on at the fall-through. Control false-skip: D trusts the block.
void tF18False(Ctx &c) {
  using ull = unsigned long long;
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  Asm a(0xe0000);
  a.alu(1);
  a.alu(2);
  const uint64_t j = a.bra(0xe0080);
  const uint64_t ft = a.alu(3);
  a.alu(4);
  a.exit();
  a.padTo(0xe0080);
  a.alu(9);
  a.exit();
  h.load(a);
  h.outcome = [](uint64_t, uint64_t) { return true; };
  h.launch(0, 1, 0, a.base);
  h.run(300);
  c.expect(h.firstAt(0xe0080) != nullptr, "the first warp did not jump");
  Asm b(j);
  b.alu(7);
  h.load(b);
  h.inval(h.now);
  h.run(20);
  h.sent.clear();
  h.bins.clear();
  h.launch(h.now, 2, 1, a.base);
  h.run(300);
  c.clean(h);
  const Sent *sj = h.firstAt(j), *sf = h.firstAt(ft);
  c.expect(sj && sj->i.kind == Kind::None && sf && !h.firstAt(0xe0080), "the second warp: %s at the old jump, %s the fall-through, %s the old target",
           sj ? kindName(sj->i.kind) : "nothing", sf ? "sent" : "not", h.firstAt(0xe0080) ? "sent" : "not");
  c.expect(h.bins["btb_false"] == 1 && h.bins["btb_inval"] == 1, "btb_false %llu, btb_inval %llu (1 each)",
           (ull)h.bins["btb_false"], (ull)h.bins["btb_inval"]);
}

/// F18 microtest 5 (F18 (6)): the local history's repair. B writes each
/// lookup's predicted direction into the branch's local-history entry, and
/// runs ahead of the loop's exit predicting it taken; the exit's redirect
/// writes the entry back as the history its checkpoint read, shifted by
/// not taken. Control repair-off: the speculative taken bits stay.
void tF18Repair(Ctx &c) {
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  Asm a(0xf0000);
  a.alu(1);
  const uint64_t top = a.alu(2);
  const uint64_t br = a.braPred(top);
  a.alu(3);
  a.exit();
  h.load(a);
  h.outcome = [br](uint64_t pc, uint64_t n) { return pc == br && n < 6; };
  h.launch(0, 1, 0, a.base);
  h.run(600);
  c.clean(h);
  c.expect(h.bins["mispredict_bwd"] == 1 && h.core.liveMask(0) == 0, "mispredict_bwd %llu (1, the exit), live %x",
           (unsigned long long)h.bins["mispredict_bwd"], h.core.liveMask(0));
  const uint16_t e = h.core.localHist(0, br, 0);
  // Listed from its second run: taken five times, then not.
  c.expect((e & 0x3f) == 0x3e, "the local history is %04x, expected ...111110", e);
}

/// F18 microtest 6 (F18 (6), (13)): four warps in step on the same code
/// train the same entries with the same (PC, history, outcome); the
/// duplicate filter drops the repeats, so about 3 of 4 TAGE updates. One
/// warp alone repeats none: its history is random. Control filter-off.
void tF18Filter(Ctx &c) {
  using ull = unsigned long long;
  for (int four = 0; four != 2 && c.ok; ++four) {
    Cfg cfg = c.cfg();
    cfg.f18 = true;
    Harness h(cfg);
    Asm a(0xa0000);
    // A tight loop in one bank: B would read it every cycle, and a full
    // update queue takes the read port from B (upd_steal; FI-28 (11)).
    a.alu(1);
    const uint64_t top = a.alu(2);
    const uint64_t rb = a.braPred(0xa0100);
    a.alu(3);
    const uint64_t lb = a.braPred(top);
    a.alu(4);
    a.exit();
    a.padTo(0xa0100);
    a.alu(5);
    a.bra(lb);
    h.load(a);
    const uint64_t kN = 80;
    h.outcome = [=](uint64_t pc, uint64_t n) {
      return pc == rb ? ((n + 1) * 0x9e3779b97f4a7c15ull) >> 63 != 0 : pc == lb ? n < kN - 1 : false;
    };
    for (unsigned w = 0; w != (four ? 4u : 1u); ++w) h.launch(w, w, w, a.base);
    h.run(12000);
    c.clean(h);
    const ull tr = h.bins["bp_train"], fl = h.bins["bp_filtered"];
    c.expect(h.execs[lb] == kN * (four ? 4 : 1), "%s: the loop resolved %llu times", four ? "four" : "one", (ull)h.execs[lb]);
    // At enqueue a duplicate never reaches the queue: fl of fl + tr.
    // Under L0 the warps drift out of step, so fewer updates repeat (FI
    // rev 80: 47% filtered, against 76% without L0).
    if (four) c.expect(tr && fl * 2 >= tr, "four warps: %llu of %llu updates filtered (a third or more)", fl, fl + tr);
    else c.expect(tr && fl * 4 <= tr, "one warp: %llu of %llu updates filtered (a fifth or fewer)", fl, fl + tr);
    // upd_steal keeps training going; under L0, four warps resolve faster
    // than one read a cycle drains, and a few arrivals drop (FI-29 (4)).
    c.expect(h.bins["upd_drop"] * 20 <= fl + tr, "%s: upd_drop %llu of %llu", four ? "four" : "one",
             (ull)h.bins["upd_drop"], fl + tr);
    if (four) c.expect(h.bins["upd_steal"] > 0, "four warps on one bank: no upd_steal");
    // A sibling allocates a longer entry between a lookup and its training
    // (FI-28 (10)): the same-tag rule trains it instead of re-allocating.
    if (four) c.expect(h.bins["tage_sametag"] > 0, "four warps in step: the same-tag rule never fired");
    // Four warps in step look up the same windows: the later waits (F18 (2)).
    if (four) c.expect(h.bins["bank_conflict"] > 0, "four warps in step: no bank_conflict");
    if (getenv("FET_F18_DUMP"))
      std::printf("  filter %d: train %llu filtered %llu drop %llu steal %llu sametag %llu conflict %llu l0 hit %llu "
                  "confirm %llu override %llu stand %llu lookup %llu mis %llu cycles %llu\n", four, tr, fl,
                  (ull)h.bins["upd_drop"], (ull)h.bins["upd_steal"], (ull)h.bins["tage_sametag"], (ull)h.bins["bank_conflict"],
                  (ull)h.bins["l0_hit"], (ull)h.bins["l0_confirm"], (ull)h.bins["l0_override"], (ull)h.bins["l0_stand"],
                  (ull)h.bins["bp_lookup"], (ull)(h.bins["mispredict_bwd"] + h.bins["mispredict_fwd"]), (ull)h.now);
  }
}


/// F18 (6): a lane split trains nothing. The guarded branch is listed by
/// the warm-up run; its redirect splits lanes 0 and 1, and no update
/// reaches the tables. Control train-split.
void tF18Split(Ctx &c) {
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  h.free_jumps = 4;
  Asm a(0x1b0000);
  a.alu(1);
  const uint64_t br = a.braPred(0x1b0010);
  a.alu(10);
  a.bra(0x1b0020);
  const uint64_t T = a.alu(20);
  a.alu(21);
  a.exit();
  a.padTo(0x1b0020);
  a.alu(30);
  a.exit();
  h.load(a);
  const uint64_t t = splitAt(c, h, a, br, T);
  if (!t) return;
  h.run(120);
  c.clean(h);
  c.expect(h.bins["btb_hit"] >= 1, "the branch was not listed (btb_hit %llu)", (unsigned long long)h.bins["btb_hit"]);
  c.expect(h.bins["bp_train"] == 0, "a split trained: bp_train %llu", (unsigned long long)h.bins["bp_train"]);
  c.expect(h.sent.back().i.final_exit, "the warp did not finish");
}


/// F18 (3), (14), rev 227: a window lists its four lowest-offset controls
/// in up to two ways of its set. Five not-taken branches in one window, run
/// in a loop: the first four are listed from the second pass, the fifth is
/// never listed, and each of its encounters is a btb_miss. Control
/// btb-keep-any (the fifth displaces one).
void tF18Btb5(Ctx &c) {
  using ull = unsigned long long;
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  Asm a(0x1c0000);
  a.alu(1);
  a.padTo(0x1c0020);
  const uint64_t top = a.pc();
  uint64_t b4 = 0;
  for (unsigned k = 0; k != 5; ++k) b4 = a.braPred(0x1c0040);
  a.padTo(0x1c0040);
  const uint64_t lb = a.braPred(top);
  a.alu(2);
  a.exit();
  h.load(a);
  const unsigned kN = 8;
  h.outcome = [=](uint64_t pc, uint64_t n) { return pc == lb ? n < kN - 1 : false; };
  h.launch(0, 1, 0, a.base);
  h.run(3000);
  c.clean(h);
  c.expect(h.execs[b4] == kN && h.core.liveMask(0) == 0, "the fifth branch resolved %llu times (%u)", (ull)h.execs[b4], kN);
  // Misses: the four and lb once each, and the fifth every pass (and once
  // more if the wrong path after the loop's exit reaches it).
  const ull un = h.bins["btb_unlisted"];
  c.expect((un == kN || un == kN + 1) && h.bins["btb_miss"] == 5 + un, "btb_miss %llu (5 + unlisted), btb_unlisted %llu (%u)",
           (ull)h.bins["btb_miss"], un, kN);
}

/// Rev 235 (FI-31): an L0 entry written while the BTB listed none of its
/// block's branches has an empty history record. B3, finding them listed,
/// confirms the block but overrides the histories: the block stands, L0
/// takes B3's record, and later hits carry it. Two not-taken branches in a
/// window, then the loop branch. Control l0-stale-keep (the confirm keeps
/// the stale record: every hit is stale).
void tF18L0Stale(Ctx &c) {
  using ull = unsigned long long;
  Cfg cfg = c.cfg();
  cfg.f18 = true;
  Harness h(cfg);
  Asm a(0x1b0000);
  a.alu(1);
  a.padTo(0x1b0020);
  const uint64_t top = a.pc();
  a.braPred(0x1b0040);
  a.braPred(0x1b0040);
  a.padTo(0x1b0040);
  const uint64_t lb = a.braPred(top);
  a.alu(2);
  a.exit();
  h.load(a);
  const unsigned kN = 40;
  h.outcome = [=](uint64_t pc, uint64_t n) { return pc == lb ? n < kN - 1 : false; };
  h.launch(0, 1, 0, a.base);
  h.run(6000);
  c.clean(h);
  c.expect(h.core.liveMask(0) == 0, "the warp did not finish");
  const ull st = h.bins["l0_rec_stale"], ho = h.bins["l0_hist_override"] + h.bins["l0_rec_stale_late"], hit = h.bins["l0_hit"];
  if (getenv("FET_F18_DUMP")) fprintf(stderr, "l0_stale: hit %llu stale %llu hist %llu late %llu write %llu over %llu stand %llu mis %llu\n", hit, st, (ull)h.bins["l0_hist_override"], (ull)h.bins["l0_rec_stale_late"], (ull)h.bins["l0_write"], (ull)h.bins["l0_override"], (ull)h.bins["l0_stand"], (ull)(h.bins["mispredict_fwd"] + h.bins["mispredict_bwd"]));
  // The stale record's histories mislead the lookups after it until L0 is
  // rewritten: kept, they cost overrides and a mispredict (the control).
  const ull mis = h.bins["mispredict_fwd"] + h.bins["mispredict_bwd"], ov = h.bins["l0_override"];
  c.expect(hit >= kN && st >= 1 && st <= 2 && ho >= 1, "l0_hit %llu, l0_rec_stale %llu (1 or 2), history overrides %llu (1 or more)", hit, st, ho);
  c.expect(mis <= 1 && ov <= 1, "%llu mispredicts and %llu L0 overrides (1 each: the loop's exit)", mis, ov);
}

/// The BTB's two halves directly (rev 227): controls allocated out of
/// order are listed in offset order; a fifth above four is refused; a new
/// lower one moves the highest out; a window that loses half 0 keeps half
/// 1's controls. Control btb-keep-any.
void tBtbHalves(Ctx &c) {
  using K = bp::Btb::K;
  const bool any = c.brk.find("btb-keep-any") != std::string::npos;
  bp::Btb b;
  const uint64_t base = 0x1f0000, win = base >> 5;
  auto offs = [&] {
    std::string s;
    const bp::Btb::List l = b.list(win, false);
    for (unsigned i = 0; i != l.n; ++i) s += std::to_string(l.c[i].off) + (i + 1 != l.n ? "," : "");
    return s;
  };
  auto alloc = [&](unsigned off) { return b.allocate(base + 2 * off, K::Branch, base, 4, nullptr, !any); };
  for (unsigned off : {6u, 2u, 4u, 1u}) alloc(off);
  c.expect(offs() == "1,2,4,6", "listed %s, expected 1,2,4,6", offs().c_str());
  const int r = alloc(7);
  c.expect(r < 0 && offs() == "1,2,4,6", "a fifth above four: %d, listed %s", r, offs().c_str());
  alloc(0);
  c.expect(offs() == "0,1,2,4", "a new lowest: listed %s, expected 0,1,2,4", offs().c_str());
  b.evictHalf(win, 0);
  c.expect(offs() == "2,4", "half 0 lost: listed %s, expected 2,4", offs().c_str());
  alloc(1);
  c.expect(offs() == "1,2,4", "after it: listed %s, expected 1,2,4", offs().c_str());
}

struct Test { const char *name; void (*fn)(Ctx &); };
const Test kTests[] = {
    {"predecode", tPredecode},       {"cold_launch", tColdLaunch}, {"launch_warm", tLaunchWarm},
    {"port_rate", tPortRate},       {"jump_wait", tJumpWait},       {"fill_drop", tFillDrop},       {"straight", tStraight},         {"jump", tJump},              {"live", tLive},              {"jump_forms", tJumpForms},
    {"redirect", tRedirect},         {"btfn", tBtfn},         {"f18_loop", tF18Loop}, {"f18_l0", tF18L0}, {"f18_l0_over", tF18L0Over},
    {"f18_ras", tF18Ras},          {"f18_false", tF18False},     {"f18_repair", tF18Repair},  {"f18_filter", tF18Filter},
    {"f18_split", tF18Split},     {"f18_btb5", tF18Btb5}, {"f18_l0_stale", tF18L0Stale}, {"btb_halves", tBtbHalves},         {"pred_bins", tPredBins},         {"credits", tCredits},        {"ckpt_full", tCkptFull},
    {"age_matrix", tAgeMatrix},      {"hold_at_branch", tHoldAtBranch}, {"row_hold", tRowHold},
    {"stale_gen", tStaleGen},        {"shared_fill", tSharedFill}, {"one_walk", tOneWalk},
    {"gen_wrap", tGenWrap},          {"kill_late", tKillLate},
    {"held_ahead", tHeldAhead},      {"pair_rule", tPairRule},
    {"switch", tSwitch},             {"merge", tMerge},            {"fair", tFair},
    {"ret_stop", tRetStop},          {"bar_park", tBarPark},       {"timed_wait", tTimedWait},
    // Slice 3.
    {"kill", tKill},                 {"conserve", tConserve},      {"end_conserve", tEndConserve},      {"pairs", tPairs},      {"demote", tDemote},          {"beats", tBeats},
    {"demote_timed", tDemoteTimed},  {"restore", tRestore},        {"kill_demoting", tKillDemoting},
    {"inval", tInval},
    {"fault_noexec", tFaultNoexec},  {"fault_bounds", tFaultBounds}, {"fault_window", tFaultWindow},
    {"fault_jump_window", tFaultJumpWindow}, {"fault_wrong_path", tFaultWrongPath},
};

/// The negative controls (Cfg::brk), each with the test that must catch it.
const char *const kControls[] = {
    "predecode-len", "predecode-format", "lat-skew", "btfn-fwd", "bin-sign-swap", "bin-kind-swap", "div-any", "warm-flip", "ind-as-jump", "ind-pred-hit", "redirect-early", "jump-free", "lb-miss-free", "credit-over",
    "ckpt-over",     "stale-gen-load", "fill-dup", "early-off",   "epoch-early",   "hold-skip",     "wp-row-skip",
    // Slice 2.
    "switch-early",  "merge-free",     "fair-late", "fair-off",     "ret-nostop",    "stale-pick",
    "release-ckpt-skip", "idle-unmarked", "release-early", "redirect-target",
    // Slice 3.
    "kill-issue",    "kill-ack-early", "launch-gen-keep", "gen-wrap-skip", "kill-late-skip", "mig-before-credits", "mig-bound-zero", "pen-skew", "beat-twice", "held-no-step",
    "timed-no-back", "restore-early",  "inval-early",   "inval-no-poison",    "free-after-notice",
    // F7.
    "noexec-skip",   "bounds-skip",    "window-skip",   "fault-nostop",
    // F16.
    "ce-adjacent",   "fill-d-late",    "jump-wait-drop", "jump-wait-keep", "fill-drop-newest",
    "lookup-hold",
    // M0's assertions (F13).
    "credit-leak",   "credit-after-kill", "redirect-after-kill", "beat-after-kill", "mig-twice",
    "kill-eats-notice", "kill-eats-fill",  "end-skip",
    // F18 (FA-41).
    "btb-off", "dir-nt", "ras-empty", "false-skip", "btb-match-off", "repair-off", "filter-off", "bp-late-skip",
    "cut-off", "bank-free", "bp-loop-1", "train-split", "ret-btb-plant", "steal-off", "sametag-off", "btb-keep-any", "l0-off", "l0-override-off", "l0-rec-off", "l0-rec-nopath", "l0-stale-keep",
};

bool runAll(const std::string &brk, bool quiet, std::string *caught) {
  unsigned bad = 0;
  for (const Test &t : kTests) {
    Ctx c;
    c.brk = brk;
    t.fn(c);
    if (!c.ok) {
      ++bad;
      if (caught && caught->empty()) *caught = std::string(t.name) + ": " + c.why;
    }
    if (!quiet) std::printf("%s %s%s%s\n", c.ok ? "ok  " : "FAIL", t.name, c.ok ? "" : ": ", c.why.c_str());
  }
  return bad == 0;
}

} // namespace

int main(int argc, char **argv) {
  if (argc > 1 && std::strcmp(argv[1], "--count") == 0) {
    std::printf("%zu\n", sizeof kTests / sizeof kTests[0] + sizeof kControls / sizeof kControls[0]);
    return 0;
  }
  if (argc > 1 && (std::strcmp(argv[1], "--pairs") == 0 || std::strcmp(argv[1], "--lat") == 0)) {
    // F13's same-cycle pairings (--pairs) or F13 (2)'s live latency checks
    // (--lat) the tests reach, every bin by name.
    const char *pre = argv[1][2] == 'p' ? "pair_" : "lat_";
    runAll("", true, nullptr);
    for (const auto &b : Harness::allBins())
      if (b.first.rfind(pre, 0) == 0) std::printf("%s %llu\n", b.first.c_str(), (unsigned long long)b.second);
    return 0;
  }
  const bool controls = argc > 1 && std::strcmp(argv[1], "--controls") == 0;
  if (!controls) {
    const bool ok = runAll("", false, nullptr);
    const size_t n = sizeof kTests / sizeof kTests[0];
    if (!ok) { std::printf("fet-test: FAILED\n"); return 1; }
    std::printf("fet-test: %zu tests passed\n", n);
    return 0;
  }
  unsigned missed = 0;
  for (const char *k : kControls) {
    std::string caught;
    const bool ok = runAll(k, true, &caught);
    if (ok) { ++missed; std::printf("control %s: NOT CAUGHT\n", k); }
    else std::printf("control %s: caught by %s\n", k, caught.c_str());
  }
  if (missed) { std::printf("fet-test: %u controls not caught\n", missed); return 1; }
  std::printf("fet-test: %zu controls caught\n", sizeof kControls / sizeof kControls[0]);
  return 0;
}
