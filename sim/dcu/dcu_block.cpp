//===-- dcu_block.cpp - the DCU model at the swap boundary ----------------===//
//
// Unpacks DCU's channels into dcu::Core's structs and packs its outputs
// back, and nothing else: the core holds every structure, timing and
// decision. Reads only DCU's own receivers and writes only its own senders
// (stub.h); the oracle is consulted for checks, never for decisions.
//
// What lives here rather than in the core: the coh_op decode, the index
// lead's check (AR 362), the testbench hooks (coverage bins, failures, the
// harness's view of dirty lines, the machine-check flag), the environment's
// knobs, and the statistics file (CCV_DCU_STATS).
//===----------------------------------------------------------------------===//
#include "stub.h"
#include "dcu_core.h"
#include "wayfold.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <memory>
#include <string>

namespace ccv {
namespace skel {
namespace {

namespace D = ccv::dcu;

unsigned envU(const char *n, unsigned d) {
  const char *v = std::getenv(n);
  return v && *v ? unsigned(std::strtoul(v, nullptr, 0)) : d;
}

class DcuModel : public Stub, D::Hooks {
public:
  DcuModel(int inst, Kernel &k) : Stub(inst, k), core_(config(k), *this) {
    // A request DCU cannot take waits in its receiver: the hold TI-22 and
    // MA-12 allow (all miss buffers in use, or a line's merge list full).
    holdsBack(ch().miu_dcu);
  }
  ~DcuModel() override {
    if (g_tp_model == this) g_tp_model = nullptr;
    const char *path = std::getenv("CCV_DCU_STATS");
    if (!path || !*path) return;
    FILE *f = std::fopen(path, "w");
    if (!f) return;
    const D::Core::Stats &s = core_.stats();
    std::fprintf(f, "{\n  \"kernel\": \"%s\",\n  \"cycles\": %llu,\n  \"counters\": {\n",
                 k_.name.c_str(), (unsigned long long)now_);
    const std::pair<const char *, uint64_t> c[] = {
        {"lookups", s.lookups}, {"hits", s.hits}, {"misses", s.misses}, {"merged", s.merged},
        {"bank_losers", s.losers}, {"waited", s.waited}, {"age_blocks", s.age_blocks},
        {"wp_right", s.wp_right}, {"wp_wrong", s.wp_wrong}, {"store_deferred", s.store_def}, {"store_lead_access", s.store_lead_access},
        {"store_rdwr_cycles", s.rd_wr_cycles}, {"store_read_wait_max", s.store_rd_wait_max}, {"fill_wait", s.fill_wait}, {"fills", s.fills},
        {"evicts", s.evicts}, {"notices", s.notices}, {"held_cycles", s.held_cycles},
        {"rsp_credit_wait", s.rsp_credit_wait}, {"at_qdepth", s.at_qdepth},
        {"at_stdata", s.at_stdata}, {"idle", s.idle}};
    for (size_t i = 0; i != sizeof c / sizeof *c; ++i)
      std::fprintf(f, "    \"%s\": %llu%s\n", c[i].first, (unsigned long long)c[i].second,
                   i + 1 == sizeof c / sizeof *c ? "" : ",");
    std::fprintf(f, "  },\n  \"bins\": {\n");
    size_t n = 0;
    for (const auto &h : hits_)
      std::fprintf(f, "    \"%s\": %llu%s\n", h.first.c_str(), (unsigned long long)h.second,
                   ++n == hits_.size() ? "" : ",");
    std::fprintf(f, "  },\n  \"peaks\": {\n");
    n = 0;
    for (const auto &p : peaks_)
      std::fprintf(f, "    \"%s\": %llu%s\n", p.first.c_str(), (unsigned long long)p.second,
                   ++n == peaks_.size() ? "" : ",");
    std::fprintf(f, "  }\n}\n");
    std::fclose(f);
  }
  const char *kind() const override { return "dcu"; }

private:
  D::Core core_;

  static D::Config config(const Kernel &k) {
    D::Config c;
    c.sets = envU("CCV_DCU_SETS", c.sets);
    if (!c.sets || (c.sets & (c.sets - 1))) c.sets = ccv::prov::kDcuSets;
    c.ways = envU("CCV_DCU_WAYS", c.ways);
    if (!c.ways || c.ways > 16) c.ways = ccv::prov::kDcuWays;
    c.age = envU("CCV_DCU_BANK_AGE", c.age);
    // 8 in the hosts until TI moves dcu-wb-refetch under the knob (DI-38,
    // TI-530 (2)): with the ack taking effect at once the refetch window
    // closes and the control goes unnoticed; 0 is the RTL's timing.
    c.wb_ack_delay = envU("CCV_DCU_WB_ACK_DELAY", 8);
    c.victim_at = envU("CCV_DCU_VICTIM_AT", c.victim_at);
    c.vdirty_lag = envU("CCV_DCU_VDIRTY_LAG", c.vdirty_lag);
    c.qdepth = envU("CCV_DCU_BANK_QDEPTH", c.qdepth);
    if (const char *v = std::getenv("CCV_DCU_FORCE_SLOT_GUAR"); v && *v && std::string(v) != "0") {
      char *e = nullptr;
      c.sg_force_p = std::string(v) == "1" ? 32 : unsigned(std::strtoul(v, &e, 10));
      c.sg_force_h = std::string(v) == "1" ? 8 : (e && *e == ':') ? unsigned(std::strtoul(e + 1, nullptr, 10)) : 0;
      if (!c.sg_force_p || !c.sg_force_h || c.sg_force_h >= c.sg_force_p) {
        std::fprintf(stderr, "CCV_DCU_FORCE_SLOT_GUAR=%s: want P:H with 0 < H < P, or 1\n", v);
        std::exit(2);
      }
    }
    c.stdata = envU("CCV_DCU_BANK_STDATA", c.stdata);
    c.wp_bits = envU("CCV_DCU_WAYPRED_BITS", c.wp_bits);
    if (const char *v = std::getenv("CCV_DCU_WAYPRED_SEL")) {
      c.wp_recent = std::string(v) != "index" && std::string(v) != "0";
      c.wp_mru = std::string(v) == "mru";
    }
    c.gap = envU("CCV_DCU_STORE_GAP", c.gap);
    c.park = envU("CCV_DCU_PARK", c.park);       // MA-66: measured before MA sets N
    c.park_w = envU("CCV_DCU_PARK_W", c.park_w);
    c.park_inflight = envU("CCV_DCU_PARK_INFLIGHT", c.park_inflight);
    c.fill_hold = envU("CCV_DCU_FILL_HOLD", c.fill_hold);   // MA on DI-169 (a); TI's param to come
    c.park_w_fill = envU("CCV_DCU_PARK_W_FILL", c.park_w_fill);
    c.park_resv = envU("CCV_DCU_PARK_RESV", c.park_resv) != 0;
    c.park_bank = envU("CCV_DCU_PARK_BANK", c.park_bank);   // MA rev 413 cap k, measured
    c.late_credit = envU("CCV_DCU_LATE_CREDIT", c.late_credit) != 0;   // MA rev 411 (a), measured first
    c.np_stale = envU("CCV_DCU_NP_STALE", c.np_stale) != 0;   // DI-158: price the tag-stale form
    c.park_free = envU("CCV_DCU_PARK_FREE", c.park_free) != 0;   // MA rev 462 (4); off until DI-156
    c.park_want = envU("CCV_DCU_PARK_WANT", c.park_want);   // DI-249 (b), MA rev 576: priced first
    c.store_hold = envU("CCV_DCU_STORE_HOLD", c.store_hold);   // MA rev 575
    c.store_gl = envU("CCV_DCU_STORE_GL", c.store_gl) != 0;    // MA rev 581 (a)
    c.park_age = envU("CCV_DCU_PARK_AGE", c.park_age) != 0;   // MA rev 416 tie-break, measured
    // The response stage's bound CHECKs hold wherever MIU yields to slot_guar
    // (TI-721/722; the stub MIU and MI's model, MI-148), so on by default;
    // CCV_DCU_RS_CHECK=0 turns them off.
    c.rs_check = true;
    c.rs_check = envU("CCV_DCU_RS_CHECK", c.rs_check) != 0;
    c.hash = envU("CCV_DCU_BANK_HASH", 0) != 0;
    c.ue_every = envU("CCV_DCU_UE_INJECT", 0);
    if (const char *v = std::getenv("CCV_DCU_UE_LINE")) {   // <hex line>[@<cycle>], MI-149
      char *e = nullptr;
      c.ue_line = std::strtoull(v, &e, 16);
      c.ue_line_at = (e && *e == '@') ? std::strtoull(e + 1, nullptr, 10) : 0;
      c.ue_line_set = true;
    }
    c.ue_merge_every = envU("CCV_DCU_UE_MERGE_INJECT", 0);   // WA-24 (23), DI-95
    c.ue_evict_every = envU("CCV_DCU_UE_EVICT_INJECT", 0);   // DI-185
    c.ue_fatal_at = envU("CCV_DCU_UE_FATAL_AT", 0);   // MI-100
    c.st_conflict = envU("CCV_DCU_ST_CONFLICT", 0);   // AR 484 (4)
    c.ue_track = envU("CCV_DCU_UE_TRACK", c.ue_track);
    c.ecc_every = envU("CCV_DCU_ECC_INJECT", 0);
    c.ce_second = envU("CCV_DCU_CE_SECOND", 1) != 0;   // MA rev 441 (2), on since TI-729 (both MIUs take it)
    // The RTL's forms, the defaults since MA rev 516 (DI-190 (iv)); each 0
    // form stays a comparison knob.
    c.order_set = envU("CCV_DCU_ORDER_SET", 1) != 0;   // MA rev 446 (2): the RTL's set compare
    c.pf_clr_drop = envU("CCV_DCU_PF_CLR_DROP", 1) != 0;   // DI-232 (3): btag's lost clear, as the RTL
    // MA's prefetcher (PF-62, MA-70; sim/dcu/dcu_pf.h), on by default since
    // MA-71 closed (MA rev 536; DA rev 144, MA-72): the PF registers reset
    // to this configuration, so EN resets to 1 and CCV_DCU_PF=0 is the
    // comparison knob.
    // CCV_DCU_PF_ENV (DI-206, MA rev 538 on TI-788): 0 takes the fields
    // PF-62's registers hold only from ccv_cru_dcu_cfg, which CRU writes
    // from the CCV_DCU_PF_* names (TI-783), the registers resetting to the
    // adopted defaults (EN 1); 1 also reads them here, at reset, as before.
    // S1 matched both ways (no knob, CCV_DCU_PF=0, DISTANCE=8 EPOCH=2048):
    // the default is 0.
    // The table's size and DI's pricing knobs have no register: read here.
    c.pf.en = true;
    if (envU("CCV_DCU_PF_ENV", 0) != 0) {
      c.pf.en = envU("CCV_DCU_PF", 1) != 0;
      if (const char *v = std::getenv("CCV_DCU_PF_MODE")) c.pf.next_line = std::string(v) == "nl";
      c.pf.degree = envU("CCV_DCU_PF_DEGREE", c.pf.degree);
      c.pf.distance = envU("CCV_DCU_PF_DISTANCE", c.pf.distance);
      c.pf.train = envU("CCV_DCU_PF_TRAIN", c.pf.train);
      c.pf.stride_max = envU("CCV_DCU_PF_STRIDE_MAX", c.pf.stride_max);
      c.pf.reserve = envU("CCV_DCU_PF_RESERVE", c.pf.reserve);
      c.pf.inflight = envU("CCV_DCU_PF_INFLIGHT", c.pf.inflight);
      c.pf.queue = envU("CCV_DCU_PF_QUEUE", c.pf.queue);
      if (const char *v = std::getenv("CCV_DCU_PF_PROMOTE")) c.pf.promote = std::string(v) != "0";
      if (const char *v = std::getenv("CCV_DCU_PF_TRAIN_ST")) c.pf.train_st = std::string(v) != "0";
      if (const char *v = std::getenv("CCV_DCU_PF_INSERT")) c.pf.insert_lru = std::string(v) != "mru";
      c.pf.throttle = envU("CCV_DCU_PF_THROTTLE", c.pf.throttle) != 0;
      c.pf.epoch = envU("CCV_DCU_PF_EPOCH", c.pf.epoch);
      c.pf.acc_lo = envU("CCV_DCU_PF_ACC_LO", c.pf.acc_lo);
      c.pf.acc_hi = envU("CCV_DCU_PF_ACC_HI", c.pf.acc_hi);
    }
    c.pf.streams = envU("CCV_DCU_PF_STREAMS", c.pf.streams);
    // MA rev 539 (DI-204 (3)): the RTL's sequencer moves this many
    // candidates a cycle into the bank queues (0: a trigger's at once).
    // MA rev 540 (on DI-207): the defaults are the RTL's form, one candidate
    // and one train a cycle through a slot a bank, the state trained at once
    // (dcu_pf_st's forwards); 0 / 0 / 8 / 1 is MA's original model.
    c.pf.expand = envU("CCV_DCU_PF_EXPAND", 1);
    // MA rev 543 (DI-209/210): the trigger's candidates held this many
    // cycles (the RTL's table and sequencer stages). 13, the RTL's count
    // (MA rev 544): the train is taken at dcu_pf_tin's pick (06), the
    // trigger leaves dcu_pf_st in 13, its first line leaves dcu_pf_seq in
    // 17 and is a bank queue's head two cycles later.
    c.pf.trig_delay = envU("CCV_DCU_PF_TRIG_DELAY", 13);
    // MA rev 547-549: dcu_pf_seq holds 4 triggers (SEQ_TRIGS, a refused
    // trigger keeps its stream's next), and dcu_pf_st runs a trigger with no
    // run-ahead left to twice the degree (FIRST_MUL).
    c.pf.seq_trigs = envU("CCV_DCU_PF_SEQ_TRIGS", 4);
    c.pf.first_mul = envU("CCV_DCU_PF_FIRST_MUL", 2);
    // MA rev 550: OFFER_GAP 3 adopted, the RTL's form (dcu_pf_bq's head
    // hidden while its pop is applied); 1 is every idle cycle.
    c.pf_offer_gap = std::max(1u, envU("CCV_DCU_PF_OFFER_GAP", 3));
    c.pf_train_rate = envU("CCV_DCU_PF_TRAIN_RATE", 1);
    c.pf_train_fifo = envU("CCV_DCU_PF_TRAIN_FIFO", 0);
    c.pf_train_lat = envU("CCV_DCU_PF_TRAIN_LAT", 0);
    c.pf_train_slots = envU("CCV_DCU_PF_TRAIN_SLOTS", 1);
    c.order_stale = envU("CCV_DCU_ORDER_STALE", 0) != 0;
    c.order_late = envU("CCV_DCU_ORDER_LATE", 1) != 0;   // DI-190 (A): the order compare flopped, the held lead's cycle wasted
    c.order_fifo = envU("CCV_DCU_ORDER_FIFO", 1) != 0;   // dcu_bctl's in-order hit FIFO with stores in it
    c.st_ready = envU("CCV_DCU_ST_READY", 2);            // DI-189 (5): a store lead never takes its own access
    c.ack_resv = envU("CCV_DCU_ACK_RESV", 1) != 0;       // DI-201, MA rev 536: the RTL's ack-slot reservation
    c.notice = envU("CCV_DCU_NOTICE", c.notice) != 0;
    // Under MI's MIU model, MIU's A2 drops every other slot on a bank
    // (MA-27), so two lookups due in one bank in one cycle never happen
    // (DI-25 (4), MA rev 156). The stub sends them; the loser path stays.
    // The MIU model is the skeleton's default (TI-911, MA-75): only
    // CCV_MIU_IMPL=stub leaves the CHECK off, as makeMiu reads it.
    {
      const char *v = std::getenv("CCV_MIU_IMPL");
      c.no_cycle_conflict = !(v && std::string(v) == "stub");
    }
    c.brk = k.brk;
    return c;
  }

  // ---- hooks ------------------------------------------------------------------
  void fail(const std::string &m) override { k_.fail("%s", m.c_str()); }
  void hit(const char *bin, uint64_t n) override {
    k_.hit(bin, n);
    hits_[bin] += n;
  }
  std::map<std::string, uint64_t> hits_;    ///< the core's bins, for CCV_DCU_STATS
  void peak(const char *bin, uint64_t v) override {
    k_.peak(bin, v);
    uint64_t &m = peaks_[bin];
    m = std::max(m, v);
  }
  std::map<std::string, uint64_t> peaks_;   ///< the core's peaks, for CCV_DCU_STATS
  void dirty(uint64_t line, const D::Line &l) override {
    k_.dcu_dirty[line].assign(l.begin(), l.end());
  }
  void clean(uint64_t line) override { k_.dcu_dirty.erase(line); }
  void fatal() override { k_.mce_raised = true; }
  void withheld(unsigned id) override { k_.ue_withheld.insert(id); }
  bool mergeRead(uint64_t tid) override {   // control ue-answer-merge only, as the stub's
    if (uidClass(tid) == IdClass::kNone) return false;
    const Record *r = k_.bySeq(uidSeq(tid));
    return r && (r->op == "ST_PRED_G" || r->op == "ST_PRED_LOCAL");
  }

  /// AR 362: the lead's set index is a copy of the lookup's phys_addr bits,
  /// and DCU refuses one that differs, by name (--break dcu-set-lead).
  void checkIndexLead(unsigned s, const Bits &req) {
    const Ch &c = ch();
    const uint64_t pa = get(req, c.miu_dcu, "phys_addr");
    const uint64_t set = (pa >> 7) & ((uint64_t(1) << ccv::prov::kWDcuSet) - 1);
    const uint64_t ls = get(req, c.miu_dcu, "lead_set_index");
    if (ls != set)
      k_.fail("dcu: slot %u req_id %u lead_set_index %llx is not its phys_addr %llx's set %llx",
              s, unsigned(get(req, c.miu_dcu, "req_id")), (unsigned long long)ls,
              (unsigned long long)pa, (unsigned long long)set);
    // TI-518, AR 405 (3): MIU's pa_fold is DCU's own fold of phys_addr
    // whenever the predictor is on (--break miu-fold-flip), as the stub's.
    const unsigned k = core_.config().wp_bits;
    const uint64_t pf = get(req, c.miu_dcu, "pa_fold");
    const unsigned sb = ccv::skel::wayFoldSetBits(core_.config().sets);
    if (k && !core_.config().wp_mru && pf != ccv::skel::wayFold(pa, k, sb))
      k_.fail("dcu: slot %u req_id %u pa_fold %llx is not its phys_addr %llx's fold %x",
              s, unsigned(get(req, c.miu_dcu, "req_id")), (unsigned long long)pf,
              (unsigned long long)pa, ccv::skel::wayFold(pa, k, sb));
  }

  D::Req decode(unsigned s, const Receiver::Msg &m) {
    const Ch &c = ch();
    D::Req r;
    r.slot = s;
    r.req_id = unsigned(get(m.payload, c.miu_dcu, "req_id"));
    r.pa = get(m.payload, c.miu_dcu, "phys_addr");
    const unsigned co = unsigned(get(m.payload, c.miu_dcu, "coh_op"));
    r.op = co == kCohRead ? D::Op::Read : co == kCohAcquireData ? D::Op::AtomRead : D::Op::Store;
    if (r.op == D::Op::Store) {
      const uint32_t mlsb = field(c.miu_dcu, "byte_mask").lsb;
      for (unsigned k = 0; k != kLine; ++k) r.mask[k] = m.payload.bit(mlsb + k);
      r.wdata = getLine(m.payload, field(c.miu_dcu, "write_data").lsb);
    }
    // A monitor's arm (PF-64, TI-808): arm_warp is an overlay on write_data's
    // low bits, which a read leaves dead.
    r.arm = get(m.payload, c.miu_dcu, "arm") != 0;
    if (r.arm) {
      const uint32_t wlsb = field(c.miu_dcu, "write_data").lsb;
      for (unsigned k = 0; k != kWWarpId; ++k) r.arm_warp |= unsigned(m.payload.bit(wlsb + k)) << k;
      k_.hit("dcu_mon_arm");
    }
    r.tid = m.tid;
    return r;
  }

  /// CCV_DCU_WARM=<line>[,<line>...] (MA 635): a bench knob, no port. Each
  /// line starts resident with the kernel's own initial memory image, before
  /// the first cycle (Core::preload); the RTL bench loads the same lines.
  void warm() {
    const char *v = std::getenv("CCV_DCU_WARM");
    if (!v || !*v) return;
    for (std::string t(v); !t.empty();) {
      const size_t c = t.find(',');
      const uint64_t pa = std::strtoull(t.substr(0, c).c_str(), nullptr, 0) & ~uint64_t(D::kLineBytes - 1);
      D::Line l{};
      for (unsigned b = 0; b != D::kLineBytes; ++b) {
        const auto it = k_.mem.find(pa + b);
        l[b] = it == k_.mem.end() ? 0 : it->second;
      }
      core_.preload(pa, l);
      hit("dcu_warm_line", 1);
      t = c == std::string::npos ? "" : t.substr(c + 1);
    }
  }

  void work() override {
    const Ch &c = ch();
    // Slice 2, part 1: a fill's ccv_mlc_dcu_rsp credit is its fill buffer,
    // home when the line is written and its last answer has left (an
    // acknowledgement's at once).
    if (!armed_) {
      armed_ = true;
      warm();
      creditAtRelease(c.mlc_dcu);
    }
    std::vector<D::Req> in;
    // Requests whose payload lands now, in slot order, unless DCU holds the
    // channel; a held one is taken the first cycle DCU accepts again. One a
    // slot a cycle: a receiver returns one credit per pop a cycle, so two
    // pops in a cycle lose one (channel.h, Receiver::pop).
    if (core_.accepting())
      for (unsigned s = 0; s != kChans[c.miu_dcu].rate; ++s)
        if (has(c.miu_dcu, s)) {
          Receiver::Msg m = take(c.miu_dcu, s);
          if (get(m.payload, c.miu_dcu, "drop")) {
            // A dropped lookup (MA-27, AR 400, AR 404): DCU reads nothing,
            // changes nothing, queues nothing, raises no CE, UE or core-fatal
            // and answers nothing; MIU refunds its entry credit itself
            // (DI-12). Controls: dcu-drop-answers serves it as a lookup, and
            // dcu-drop-credit returns an entry credit for it, which MIU must
            // refuse past its reset count.
            k_.hit("dcu_drop");
            if (k_.brk == "dcu-drop-credit")
              ++cred_ent_[core_.bankOf(get(m.payload, c.miu_dcu, "phys_addr"))];
            if (k_.brk != "dcu-drop-answers") continue;
          }
          checkIndexLead(s, m.payload);
          in.push_back(decode(s, m));
        }
    std::optional<D::Fill> fill;
    if (has(c.mlc_dcu, 0)) {
      Receiver::Msg m = take(c.mlc_dcu, 0);
      D::Fill f;
      f.id = unsigned(get(m.payload, c.mlc_dcu, "req_id"));
      f.line = getLine(m.payload, field(c.mlc_dcu, "line_data").lsb);
      f.miss = get(m.payload, c.mlc_dcu, "miss") != 0;
      f.own = get(m.payload, c.mlc_dcu, "ownership") != 0;
      fill = f;
    }
    // Slice 2, part 4: an inbound probe (MLC's own req_id: its probe buffer).
    std::optional<D::Probe> prb;
    if (has(prb_in_, 0)) {
      Receiver::Msg m = take(prb_in_, 0);
      D::Probe q;
      q.id = unsigned(get(m.payload, prb_in_, "req_id"));
      q.pa = get(m.payload, prb_in_, "phys_addr");
      q.inval = get(m.payload, prb_in_, "invalidate_or_downgrade") != 0;
      prb = q;
    }
    D::Ports p;
    for (unsigned s = 0; s != D::kSlots; ++s) {
      p.rsp_can[s] = can(c.dcu_miu, s);
      p.rsp_credits[s] = credits(c.dcu_miu, s);
      p.ntc_can[s] = can(c.fill_ntc, s);
    }
    p.mlc_can = can(c.dcu_mlc, 0);
    p.prb_can = can(prb_ack_, 0);
    p.mon_clr = uint32_t(fabIn("rau_dcu_clr"));
    const D::Out o = core_.cycle(now_, in, fill, p, prb);
    tpCycle(in, fill, prb, o);
    // dcu_mwake (PF-64, TI-808): one wake a cycle, DCU's flop, no credit.
    fabOut("dcu_mwake_valid", o.mwake >= 0);
    fabOut("dcu_mwake_id", o.mwake >= 0 ? unsigned(o.mwake) : 0u);
    // The slot-guarantee level (MA-67 part B, TI-721/722): fabOut drives it
    // next cycle, DCU's flop; MIU flops it again (CCV_LAT_SLOT_GUAR 2).
    fabOut("slot_guar", o.slot_guarantee);
    if (o.prb_ack) {
      Bits b = msgOf(prb_ack_);
      put(b, prb_ack_, "req_id", o.prb_ack->id);
      put(b, prb_ack_, "ack", o.prb_ack->data);
      if (o.prb_ack->data) putLine(b, field(prb_ack_, "dirty_data").lsb, o.prb_ack->line);
      send(prb_ack_, 0, b, makeUid(IdClass::kNone, 0));
    }
    for (unsigned k = 0; k != o.fill_release; ++k) release(c.mlc_dcu, 0);
    for (const auto &n : o.notices) {
      Bits b = msgOf(c.fill_ntc);
      put(b, c.fill_ntc, "req_id", n.req_id);
      send(c.fill_ntc, n.slot, b, n.tid);
    }
    for (const D::Rsp &r : o.rsps) {
      Bits b = msgOf(c.dcu_miu);
      put(b, c.dcu_miu, "req_id", r.req_id);
      // The req_id leads the response, with the slot's valid (MA-52 (A),
      // DI-89; TI-659 step 1): --break dcu-lead-req-id flips its low bit.
      put(b, c.dcu_miu, "lead_req_id", r.req_id ^ (k_.brk == "dcu-lead-req-id" ? 1u : 0u));
      if (r.data) putLine(b, field(c.dcu_miu, "read_data").lsb, r.line);
      // MA-28 (c), AR 401: the stored check bits of the line as written, and
      // the stored bit in error the core's arrays hold (CCV_DCU_ECC_INJECT)
      // flipped under them, as the data array reads it. dcu-ecc-recode, the
      // control, codes the bad line instead, so MIU's syndrome misses it.
      Line ln = getLine(b, field(c.dcu_miu, "read_data").lsb);
      if (r.flip >= 0) ln[unsigned(r.flip) / 8] ^= uint8_t(1u << (r.flip % 8));
      if (r.flip2 >= 0) ln[unsigned(r.flip2) / 8] ^= uint8_t(1u << (r.flip2 % 8));
      putCheckBits(b, field(c.dcu_miu, "check_bits").lsb,
                   k_.brk == "dcu-ecc-recode" ? ln : getLine(b, field(c.dcu_miu, "read_data").lsb));
      putLine(b, field(c.dcu_miu, "read_data").lsb, ln);
      put(b, c.dcu_miu, "hit", r.hit);
      put(b, c.dcu_miu, "mlc_miss", r.mlc_miss);
      put(b, c.dcu_miu, "ownership_granted", r.own);
      send(c.dcu_miu, r.slot, b, r.tid);
    }
    if (o.mlc) {
      Bits b = msgOf(c.dcu_mlc);
      put(b, c.dcu_mlc, "phys_addr", o.mlc->pa);
      const unsigned co = o.mlc->op == D::MlcOp::Read ? kCohRead
                          : o.mlc->op == D::MlcOp::Write ? kCohWrite
                          : o.mlc->op == D::MlcOp::AcquireData ? kCohAcquireData
                                                               : kCohAcquirePerm;
      put(b, c.dcu_mlc, "coh_op", co);
      put(b, c.dcu_mlc, "req_id", o.mlc->id);
      if (o.mlc->data) putLine(b, field(c.dcu_mlc, "writeback_data").lsb, o.mlc->line);
      send(c.dcu_mlc, 0, b,
           o.mlc->tid ? o.mlc->tid : makeUid(IdClass::kTxn, g_unowned_txn++));
    }
    // MA-25's credit returns on ccv_dcu_miu_cred (TI, landing the channel):
    // the core's two vectors, kept a count a bank while the channel cannot
    // take them, so a return is never lost (OI-18 rule: DI owns this file).
    for (unsigned b = 0; b != ccv::kDcuBanks; ++b) {
      cred_ent_[b] += o.ent_ret >> b & 1u;
      cred_std_[b] += o.std_ret >> b & 1u;
    }
    // dcu_cred (MA 636 (2), DI-278 (2)): the valid is the OR of the bits, so
    // a child's flops take them a cycle before the valid leads, and the
    // payload lands from a second stage the cycle after (the channel's lead
    // then landing). The model takes the same two cycles: what this cycle
    // gathers is sent two cycles on.
    if (cred_snd_v_ && can(c.dcu_cred, 0)) {
      Bits b = msgOf(c.dcu_cred);
      put(b, c.dcu_cred, "ent_ret", cred_snd_ent_);
      put(b, c.dcu_cred, "std_ret", cred_snd_std_);
      send(c.dcu_cred, 0, b, makeUid(IdClass::kNone, 0));
      cred_snd_v_ = false;
    }
    if (!cred_snd_v_ && cred_dly_v_) {
      cred_snd_v_ = true;
      cred_snd_ent_ = cred_dly_ent_;
      cred_snd_std_ = cred_dly_std_;
      cred_dly_v_ = false;
    }
    if (!cred_dly_v_) {
      uint64_t ent = 0, std = 0;
      for (unsigned b = 0; b != ccv::kDcuBanks; ++b) {
        if (cred_ent_[b]) ent |= uint64_t(1) << b;
        if (cred_std_[b]) std |= uint64_t(1) << b;
      }
      // --break dcu-extra-credit: an entry credit on bank 0 that MIU never
      // spent, at the first chance, which MIU must refuse by name (MA-25).
      const bool extra = k_.brk == "dcu-extra-credit" && !extra_sent_;
      if (extra) ent |= 1;
      if (ent || std) {
        cred_dly_v_ = true;
        cred_dly_ent_ = ent;
        cred_dly_std_ = std;
        for (unsigned k = 0; k != ccv::kDcuBanks; ++k) {
          if (cred_ent_[k]) --cred_ent_[k];
          if (cred_std_[k]) --cred_std_[k];
        }
        if (extra) extra_sent_ = true;
      }
    }
    // CRU's config access (ccv_cru_dcu_cfg; MA-72, PF-62): one outstanding,
    // answered in order on ccv_dcu_cru_cfg_rsp from the prefetcher's
    // registers (Core::cfgAccess; cfg_rdata 0 for a write).
    if (has(c.cru_dcu_cfg, 0) && can(c.dcu_cru_cfg_rsp, 0)) {
      const Bits m = take(c.cru_dcu_cfg, 0).payload;
      const bool wr = get(m, c.cru_dcu_cfg, "cfg_op") != 0;
      const uint32_t d = core_.cfgAccess(wr, unsigned(get(m, c.cru_dcu_cfg, "cfg_addr")),
                                         uint32_t(get(m, c.cru_dcu_cfg, "cfg_wdata")));
      Bits r = msgOf(c.dcu_cru_cfg_rsp);
      put(r, c.dcu_cru_cfg_rsp, "cfg_rdata", d);
      send(c.dcu_cru_cfg_rsp, 0, r, makeUid(IdClass::kNone, 0));
    }
    if (o.ue_raise || ue_owed_) {
      ue_owed_ = true;
      if (can(c.dcu_cru_err, 0)) {
        Bits e = msgOf(c.dcu_cru_err);
        put(e, c.dcu_cru_err, "ue", 1);
        put(e, c.dcu_cru_err, "ce_alert", 0);
        send(c.dcu_cru_err, 0, e, makeUid(IdClass::kNone, 0));
        ue_owed_ = false;
      }
    }
  }
  // The SV-hosted lockstep's tp-idle check (MA 637; test/dcu/svh.py): the
  // test-port classes (D::TpClass) whose shadow events fire this cycle, from
  // what lands, what leaves, the core's counters and its queues. The RTL has
  // those ports tied 0, so any bit means the run left the L1-hit path.
  void tpCycle(const std::vector<D::Req> &in, const std::optional<D::Fill> &fill,
               const std::optional<D::Probe> &prb, const D::Out &o) {
    unsigned m = core_.tpQueues();
    const D::Core::Stats &s = core_.stats();
    for (const D::Req &r : in)
      if (r.op != D::Op::Read) m |= D::kTpStore;
    if (s.misses != tp_s_.misses || s.merged != tp_s_.merged || o.mlc) m |= D::kTpMiss;
    if (fill || s.fills != tp_s_.fills || s.notices != tp_s_.notices || s.held_cycles != tp_s_.held_cycles ||
        o.fill_release || !o.notices.empty())
      m |= D::kTpFill;
    if (s.store_def != tp_s_.store_def || s.at_stdata != tp_s_.at_stdata) m |= D::kTpStore;
    if (s.evicts != tp_s_.evicts) m |= D::kTpWb;
    if (prb || o.prb_ack) m |= D::kTpPrb;
    if (o.mwake >= 0 || core_.lastMonArm() != tp_marm_ || core_.lastMonTouch() != tp_mtouch_) m |= D::kTpMon;
    const D::Pf::Counters pc = core_.tpPfCounts();
    if (pc.issued != tp_pf_.issued || pc.useful != tp_pf_.useful || pc.late != tp_pf_.late ||
        pc.dropped != tp_pf_.dropped || pc.evicted_unused != tp_pf_.evicted_unused || pc.replaced != tp_pf_.replaced)
      m |= D::kTpPf;
    if (s.ce != tp_s_.ce || o.ue_raise || ue_owed_) m |= D::kTpErr;
    tp_s_ = s;
    tp_pf_ = pc;
    tp_marm_ = core_.lastMonArm();
    tp_mtouch_ = core_.lastMonTouch();
    tp_mask_ = m;
    g_tp_model = this;
  }
  unsigned tp_mask_ = 0;
  D::Core::Stats tp_s_;
  D::Pf::Counters tp_pf_;
  uint64_t tp_marm_ = 0, tp_mtouch_ = 0;

public:
  static DcuModel *g_tp_model;
  unsigned tpMask() const { return tp_mask_; }

private:
  bool ue_owed_ = false;
  bool armed_ = false;
  // The probe channels, which stub.h's Ch does not name yet.
  const unsigned prb_in_ = chanId("ccv_mlc_dcu_probe");
  const unsigned prb_ack_ = chanId("ccv_dcu_mlc_probe_ack");
  bool extra_sent_ = false;
  std::array<unsigned, ccv::kDcuBanks> cred_ent_{}, cred_std_{};
  // dcu_cred's two stages: the returns gathered last cycle (dly), and
  // those gathered the cycle before, sent this one (snd).
  bool cred_dly_v_ = false, cred_snd_v_ = false;
  uint64_t cred_dly_ent_ = 0, cred_dly_std_ = 0;
  uint64_t cred_snd_ent_ = 0, cred_snd_std_ = 0;
  bool credOwed() const {
    for (unsigned b = 0; b != ccv::kDcuBanks; ++b)
      if (cred_ent_[b] || cred_std_[b] || cred_dly_v_ || cred_snd_v_)
        return true;
    return false;
  }
  bool busy() const override { return core_.busy() || ue_owed_ || credOwed(); }
};

DcuModel *DcuModel::g_tp_model = nullptr;

} // namespace

/// The DCU model (sim/dcu/), behind TI's makeDcu hook (DI-1).
std::unique_ptr<Block> makeDcuModel(int inst, Kernel &k) { return std::make_unique<DcuModel>(inst, k); }

} // namespace skel
} // namespace ccv

/// The SV-hosted DCU lockstep's tp-idle check (MA 637, test/dcu/svh.py): the
/// D::TpClass bits of the model's last cycle, read by the wrapper each cycle.
/// 0 before the model's first cycle, and in a host with no DCU model.
extern "C" int ccv_dcu_svh_tp() {
  const auto *m = ccv::skel::DcuModel::g_tp_model;
  return m ? int(m->tpMask()) : 0;
}
