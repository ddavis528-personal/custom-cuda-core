//===-- rarb_tb.cpp - dcu_rarb bench: the response slots and the re-read go ===//
//
// Drives dcu_rarb as its neighbours do (DCU tab rev 216; DI-142 to DI-148):
// dcu_bctl's 8 banks, each answering at most every other cycle, each answer
// a cycle after its lead: contracted answers on their own slot 4 cycles
// after ccv_miu_dcu_req's valid on it (some dropped), late answers (some
// aged), and a go's re-read on its promised slot at the go's D3; dcu_fill's
// 4 buffers, each fill landing (2 cycles pending), its listing lead, then
// listed with 1 to 4 answers and a merge list, its count falling by the atk
// it is given a cycle on, freed once written and answered; dcu_park's want
// and old bits per bank (no dcu_bctl free bit: the go wins its bank, MA rev
// 571 (4a), and an answer its re-read meets yields, late); MIU's credit back the
// cycle after each valid (MIU takes every response as it lands,
// sim/miu/miu_block.cpp, its credit flop's D the valid on the wire), so a
// decision's credit is counted again 4 decisions on and a slot at one
// answer a cycle never runs short of its CCV_CREDIT_DEPTH (rarb_rsp_credit).
// Checks every cycle against a value model written as the DCU model's slot
// loop (sim/dcu/dcu_core.cpp: the late answers' rank, then each on the
// lowest free slot; parkReread's go), a slot at a time: each slot's valid,
// source, list index and req_id, the lost bits, the counts given, the gos
// and their slots, and the level.
// --seed n picks the stimulus. --cg <idle|medium|high> <vcd> runs one
// clock-gating scenario (tools/check-cg.py). --control rbf runs the
// CCV_CTL_RARB_REREAD_BEFORE_FILL build (a go while a fill answer is owed)
// against the normal model; it must fail with mismatches. --control
// leaduncounted runs CCV_CTL_RARB_LEAD_UNCOUNTED (a fill's lead count left
// out of the go's; DI-169 (a)) the same way, and --control ackcollide
// CCV_CTL_RARB_ACK_COLLIDE (ack-lane-collide, DI-189 (6): a bank's ack
// dropped when the bank answers in the same cycle), and --control goblocked
// CCV_CTL_RARB_GO_BLOCKED (a go held by its bank's answer, MA rev 571 (4a)),
// and --control gobooked CCV_CTL_RARB_GO_BOOKED (a go over dcu_bctl's bkw
// and fhq, which the bench drives at random; MA rev 576-579).
// The store's ack lane (DI-189 (6), MA's ruling): a quarter of the
// lookups on a slot are stores that hit, whose ack comes on dcu_bctl's lane
// (its lead at D2 with the lookup's slot on aoslot, the ack at D3) on its
// lookup's slot, beside whatever its bank answers then: a re-read's, or a
// late answer (a store lead that lost to either, MA rev 514 (6)). The
// model holds each slot's ack bit and its req_id from the lane. The slot is
// reserved from the lead (a flop; a store that missed holds it from the
// late and fill answers that cycle too).
//===----------------------------------------------------------------------===//
#include "Vdcu_rarb.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "ccv_params.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned NBK = ccv::kDcuBanks, NS = ccv::prov::kDcacheLookups, NFB = ccv::kCreditDepth,
                   NCR = ccv::kCreditDepth, LD = 4, WI = ccv::prov::kWReqMiuDcu, WLE = WI + 7,
                   PWF = ccv::prov::kDcuParkWFill, NP = 4, NSRC = NBK + NFB, AGMAX = 7;

int g_argc;
char **g_argv;

template <typename W> void setBit(W &w, unsigned bit, bool v) {
  const uint32_t m = uint32_t(1) << (bit % 32);
  w[bit / 32] = v ? (w[bit / 32] | m) : (w[bit / 32] & ~m);
}

struct Ans {
  bool v = false, late = false, aged = false;
  unsigned rid = 0, slot = 0;
};

// The value model of the module's flops, cycle by cycle.
struct Model {
  struct In {
    std::array<bool, NBK> avl{}, want{}, old{};
    std::array<bool, NBK> bkw{}, fhq{};   // dcu_bctl's: a booked write near, a held fill
    std::array<bool, NBK> aown{};       // of the leads, an answer on its own slot
    std::array<unsigned, NBK> aoslot{};
    std::array<Ans, NBK> a{};
    std::array<bool, NBK> kl{};          // the ack lane's lead (a store at D2)
    std::array<Ans, NBK> k{};            // the ack at D3: valid, req_id, slot
    std::array<bool, NFB> bnl{};
    std::array<unsigned, NFB> fcnt{};                    // the count read at the lead
    std::array<unsigned, NBK> fjunk{};                   // the banks' count reads otherwise
    std::array<std::array<unsigned, LD>, NFB> brid{};   // the list items' req_ids
    bool fpend = false;
    std::array<bool, NS> crt{}, rv{};
  };
  // Ungated.
  bool fq = false, gq = false, lvl = false;
  std::array<bool, NS> sl{};   // dcu_rslot's lead (DI-149)
  bool anysl() const { return std::any_of(sl.begin(), sl.end(), [](bool x) { return x; }); }
  std::array<bool, NS> crf{};   // credits back, captured
  // The D3 flops.
  std::array<bool, NS> sv{}, sak{};
  std::array<bool, NS> kres{};   // the ack lane's slots, reserved from its lead (ungated)
  std::array<unsigned, NS> ssel{}, sfi{}, srid{};
  std::array<bool, NBK> lost{};
  std::array<unsigned, NFB> atk{};
  // The fill state.
  std::array<unsigned, NFB> rem{}, tk{}, fag{};
  std::array<uint64_t, NFB> seq{};
  uint64_t nseq = 0;
  // The credits; the go, its slot, the promises.
  std::array<unsigned, NS> cr{};
  std::array<bool, NBK> go{};
  std::array<unsigned, NBK> gsl{};
  std::array<std::array<bool, NS>, NP> pp{};
  // Coverage.
  unsigned c_lost = 0, c_fill = 0, c_fill2 = 0, c_go = 0, c_aged = 0, c_credit = 0, c_lvl = 0, c_fblk = 0,
           c_own = 0, c_late = 0, c_ack = 0, c_ackboth = 0, c_bkw = 0;

  Model() { cr.fill(NCR); }

  void step(const In &in) {
    // The buffers now, and last cycle's takes (before this step updates them).
    const auto atko = atk;
    std::array<unsigned, NFB> fown{}, tke{}, fage{};
    for (unsigned b = 0; b != NFB; ++b) {
      fown[b] = rem[b];
      tke[b] = tk[b];
      fage[b] = fag[b];
    }
    // D3: answers on their own slot.
    std::array<bool, NS> used{}, svn{}, sakn{};
    std::array<unsigned, NS> sseln{}, sfin{}, sridn{};
    std::array<bool, NBK> lostn{};
    std::array<unsigned, NFB> tkn{};
    for (unsigned b = 0; b != NBK; ++b)
      if (in.a[b].v && !in.a[b].late) {
        const unsigned s = in.a[b].slot;
        used[s] = svn[s] = true;
        sseln[s] |= 1u << b;
        sridn[s] |= in.a[b].rid;
        ++c_own;
      }
    // A store's ack on its own slot, the bank's second lane.
    for (unsigned b = 0; b != NBK; ++b)
      if (in.k[b].v) {
        const unsigned s = in.k[b].slot;
        svn[s] = sakn[s] = true;   // its slot reserved at its lead (kres)
        sridn[s] |= in.k[b].rid;
        ++c_ack;
        if (in.a[b].v) ++c_ackboth;
      }
    for (unsigned s = 0; s != NS; ++s) used[s] = used[s] || kres[s];
    // The late answers take the slots free of these in order; a slot's
    // credit is checked after: a bank's answer on a slot without one beyond
    // the promises is lost, a fill answer waits unless its slot and every
    // free one before it have one.
    std::array<bool, NS> fr{}, crl{}, pcs{};
    for (unsigned s = 0; s != NS; ++s) {
      fr[s] = !used[s];
      crl[s] = cr[s] > unsigned(pp[0][s] + pp[1][s] + pp[2][s]);
      pcs[s] = (s == 0 || pcs[s - 1]) && (used[s] || crl[s]);
    }
    auto slot = [&]() {
      for (unsigned s = 0; s != NS; ++s)
        if (fr[s]) {
          fr[s] = false;
          return int(s);
        }
      return -1;
    };
    auto bank = [&](unsigned b) {
      ++c_late;
      const int s = slot();
      if (s < 0 || !crl[unsigned(s)]) {
        lostn[b] = true;
        ++c_lost;
        if (s >= 0) ++c_credit;
        return;
      }
      svn[unsigned(s)] = true;
      sseln[unsigned(s)] |= 1u << b;
      sridn[unsigned(s)] |= in.a[b].rid;
    };
    // 1. aged late bank answers, lowest bank first.
    for (unsigned b = 0; b != NBK; ++b)
      if (in.a[b].v && in.a[b].late && in.a[b].aged) {
        bank(b);
        ++c_aged;
      }
    // 2. fill answers, the oldest listing first, in list order.
    std::vector<unsigned> ord;
    for (unsigned b = 0; b != NFB; ++b)
      if (fown[b]) ord.push_back(b);
    std::sort(ord.begin(), ord.end(), [&](unsigned x, unsigned y) { return seq[x] < seq[y]; });
    unsigned fb_given = 0;
    for (unsigned b : ord) {
      for (unsigned j = 0; j < fown[b]; ++j) {
        const int s = slot();
        if (s < 0) break;
        if (!pcs[unsigned(s)]) {
          ++c_credit;
          continue;
        }
        const unsigned li = (tke[b] + j) % LD;
        svn[unsigned(s)] = true;
        sseln[unsigned(s)] |= 1u << (NBK + b);
        sfin[unsigned(s)] = li;
        sridn[unsigned(s)] |= in.brid[b][li];
        ++tkn[b];
        ++c_fill;
      }
      fb_given += tkn[b] != 0;
    }
    if (fb_given > 1) ++c_fill2;
    // 3. the other late bank answers, lowest bank first.
    for (unsigned b = 0; b != NBK; ++b)
      if (in.a[b].v && in.a[b].late && !in.a[b].aged) bank(b);
    // The D3 flops.
    bool d3en = anysl();
    for (unsigned b = 0; b != NFB; ++b) d3en = d3en || fown[b] || atk[b];
    for (unsigned s = 0; s != NS; ++s) d3en = d3en || sv[s];
    for (unsigned b = 0; b != NBK; ++b) d3en = d3en || lost[b];
    // The go at G.
    std::array<bool, NS> gf{};
    std::array<bool, NS> crg{};
    for (unsigned s = 0; s != NS; ++s) {
      crg[s] = cr[s] > unsigned(pp[0][s] + pp[1][s] + pp[2][s] + pp[3][s]);
      gf[s] = !in.rv[s] && crg[s];   // MA rev 467 (2): a credited free slot
    }
    // MA rev 467 (1), DI-169 (a): a fill's F holds every go; the k-th go
    // goes only while the free slots at L outnumber the fill answers owed
    // by more than k.
    bool fblk = in.fpend;
    unsigned nfill = 0, nfree = 0, rank = 0;
    for (unsigned b = 0; b != NFB; ++b) nfill += in.bnl[b] ? in.fcnt[b] : fown[b];   // the lead's from fcnt (DI-169 (a))
    for (unsigned s = 0; s != NS; ++s) nfree += !in.rv[s];
    std::array<bool, NBK> gon{};
    std::array<unsigned, NBK> gsln{};
    std::array<bool, NS> pp0{};
    auto gslot = [&]() {
      for (unsigned s = 0; s != NS; ++s)
        if (gf[s]) {
          gf[s] = false;
          return int(s);
        }
      return -1;
    };
    for (unsigned pass = 0; pass != 2; ++pass)
      for (unsigned b = 0; b != NBK; ++b) {
        const bool w = in.want[b] && !go[b] && gq;
        if (!w || in.old[b] != (pass == 0)) continue;
        if (in.bkw[b] || in.fhq[b]) {   // dcu_bctl withholds the go (MA rev 576-579)
          ++c_bkw;
          continue;
        }
        const bool lim = nfree > nfill + rank++;
        if (fblk || !lim) {
          ++c_fblk;
          continue;
        }
        const int s = gslot();
        if (s < 0) continue;
        gon[b] = true;
        gsln[b] = unsigned(s);
        pp0[unsigned(s)] = true;
        ++c_go;
      }
    bool gen = gq;
    for (unsigned b = 0; b != NBK; ++b) gen = gen || go[b];
    // The fill state.
    bool fen = fq;   // owed before last cycle's takes
    for (unsigned b = 0; b != NFB; ++b) fen = fen || fown[b] + atk[b] != 0;
    // Update, every flop from the old state.
    bool anyold = false, anyfold = false;
    for (unsigned b = 0; b != NBK; ++b) anyold |= in.old[b];
    for (unsigned b = 0; b != NFB; ++b) anyfold |= fown[b] && fag[b] >= PWF;
    if (anyold || anyfold) ++c_lvl;
    bool wf = false;
    for (unsigned b = 0; b != NBK; ++b) wf |= in.want[b];
    for (unsigned s = 0; s != NS; ++s) cr[s] = cr[s] - svn[s] + crf[s];
    crf = in.crt;
    if (fen)
      for (unsigned b = 0; b != NFB; ++b) {
        const unsigned an = std::min(fage[b] + 1, AGMAX);
        if (in.bnl[b]) seq[b] = nseq++;
        rem[b] = in.bnl[b] ? in.fcnt[b] : fown[b] - tkn[b];
        tk[b] = in.bnl[b] ? 0 : (tke[b] + tkn[b]) % LD;
        fag[b] = in.bnl[b] || !fown[b] ? 0 : an;
      }
    if (d3en) {
      sv = svn;
      sak = sakn;
      ssel = sseln;
      sfi = sfin;
      srid = sridn;
      lost = lostn;
      atk = tkn;
    }
    const auto ppo = pp;
    for (unsigned k = NP - 1; k != 0; --k) pp[k] = pp[k - 1];
    if (gen) {
      go = gon;
      gsl = gsln;
      pp[0] = pp0;
    }
    {
      bool late = false, fill = in.fpend;
      for (unsigned b = 0; b != NBK; ++b) late = late || (in.avl[b] && !in.aown[b]);
      for (unsigned b = 0; b != NFB; ++b) fill = fill || in.bnl[b] || fown[b] + atko[b] != 0;
      std::array<bool, NS> sln{};
      for (unsigned s = 0; s != NS; ++s) {
        sln[s] = late || fill || ppo[NP - 2][s];
        for (unsigned b = 0; b != NBK; ++b) sln[s] = sln[s] || ((in.aown[b] || in.kl[b]) && in.aoslot[b] == s);
      }
      sl = sln;
      std::array<bool, NS> kr{};
      for (unsigned b = 0; b != NBK; ++b)
        if (in.kl[b]) kr[in.aoslot[b]] = true;
      kres = kr;
    }
    fq = in.fpend;
    {
    }
    gq = wf;   // the fill hold is its own cycle's alone (DI-169 (a))
    lvl = anyold || anyfold;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_rarb> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_rarb>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
  }
  ~Bench() {
    if (vcd) vcd->close();
    dut->final();
  }
  void eval() {
    dut->eval();
    if (vcd) vcd->dump(t);
    t += 5;
  }
  void edge() {
    dut->dcu_core_clk = 0;
    eval();
    dut->dcu_core_clk = 1;
    eval();
    ++cyc;
  }
  void drive(const Model::In &in) {
    uint32_t avl = 0, av = 0, alate = 0, aage = 0, aslot = 0, want = 0, old = 0, bkw = 0, fhq = 0;
    uint64_t arid = 0;
    for (unsigned b = 0; b != NBK; ++b) {
      avl |= uint32_t(in.avl[b]) << b;
      av |= uint32_t(in.a[b].v) << b;
      alate |= uint32_t(in.a[b].v && in.a[b].late) << b;
      aage |= uint32_t(in.a[b].v && in.a[b].aged) << b;
      aslot |= (in.a[b].v ? in.a[b].slot : 0u) << (2 * b);
      arid |= uint64_t(in.a[b].v ? in.a[b].rid : 0u) << (WI * b);
      want |= uint32_t(in.want[b]) << b;
      old |= uint32_t(in.old[b]) << b;
      bkw |= uint32_t(in.bkw[b]) << b;
      fhq |= uint32_t(in.fhq[b]) << b;
    }
    dut->avl_cc05h = avl;
    uint32_t aown = 0, aoslot = 0;
    for (unsigned b = 0; b != NBK; ++b) {
      aown |= uint32_t(in.aown[b]) << b;
      aoslot |= (in.aown[b] ? in.aoslot[b] : in.aoslot[b] & 3) << (2 * b);
    }
    dut->aown_cc05h = aown;
    uint32_t kl = 0, kv = 0, kslot = 0;
    uint64_t krid = 0;
    for (unsigned b = 0; b != NBK; ++b) {
      kl |= uint32_t(in.kl[b]) << b;
      kv |= uint32_t(in.k[b].v) << b;
      kslot |= (in.k[b].v ? in.k[b].slot : 0u) << (2 * b);
      krid |= uint64_t(in.k[b].v ? in.k[b].rid : 0u) << (WI * b);
    }
    dut->kl_cc05h = kl;
    dut->kv_cc05h = kv;
    dut->kslot_cc05h = kslot;
    dut->krid_cc05h = krid;
    dut->aoslot_cc05h = aoslot;
    dut->av_cc05h = av;
    dut->alate_cc05h = alate;
    dut->aage_cc05h = aage;
    dut->aslot_cc05h = aslot;
    dut->arid_cc05h = arid;
    dut->want_cc05h = want;
    dut->old_cc05h = old;
    dut->bkw_cc05h = bkw;
    dut->fhq_cc05h = fhq;
    uint32_t bnl = 0, fcnt = 0, crt = 0, rv = 0;
    bool lead = false;
    for (unsigned b = 0; b != NFB; ++b)
      if (in.bnl[b]) {
        // The fill's bank (a pattern of the buffer and count) reads it; the
        // others read zero.
        fcnt |= in.fcnt[b] << (3 * ((b * 3 + in.fcnt[b]) % NBK));
        lead = true;
      }
    if (!lead)
      for (unsigned k = 0; k != NBK; ++k) fcnt |= (in.fjunk[k] & 7) << (3 * k);
    for (unsigned b = 0; b != NFB; ++b) {
      bnl |= uint32_t(in.bnl[b]) << b;
      for (unsigned j = 0; j != LD; ++j) {
        const unsigned base = (b * LD + j) * WLE;
        for (unsigned i = 0; i != WLE; ++i) {
          // The req_id on top; the rest a pattern of the buffer and item.
          const bool bit = i >= WLE - WI ? (in.brid[b][j] >> (i - (WLE - WI))) & 1 : ((b * 7 + j * 3 + i) & 1);
          setBit(dut->blist_cc05h, base + i, bit);
        }
      }
    }
    for (unsigned s = 0; s != NS; ++s) {
      crt |= uint32_t(in.crt[s]) << s;
      rv |= uint32_t(in.rv[s]) << s;
    }
    dut->bnl_cc05h = bnl;
    dut->fcnt_cc05h = fcnt;
    dut->fpend_cc05h = in.fpend;
    dut->crt_cc05h = crt;
    dut->rv_cc05h = rv;
  }
  void reset() {
    dut->rst_n = 0;
    drive(Model::In{});
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "rarb: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void step(const Model::In &in) {
    drive(in);
    edge();
    m.step(in);
    for (unsigned s = 0; s != NS; ++s) {
      checked += 4;
      const std::string sl = " (slot " + std::to_string(s) + ")";
      if (bool(dut->sv_cc06h >> s & 1) != m.sv[s]) fail("valid differs" + sl);
      ++checked;
      if (bool(dut->sak_cc06h >> s & 1) != m.sak[s]) fail("ack differs" + sl);
      if (unsigned(dut->ssel_cc06h >> (NSRC * s) & ((1u << NSRC) - 1)) != m.ssel[s])
        fail("source differs" + sl + ": " + std::to_string(unsigned(dut->ssel_cc06h >> (NSRC * s) & 0xfff)) +
             " model " + std::to_string(m.ssel[s]));
      if (unsigned(dut->sfi_cc06h >> (2 * s) & 3) != m.sfi[s]) fail("list index differs" + sl);
      if (unsigned(dut->srid_cc06h >> (WI * s) & ((1u << WI) - 1)) != m.srid[s]) fail("req_id differs" + sl);
    }
    for (unsigned b = 0; b != NBK; ++b) {
      checked += 3;
      const std::string bk = " (bank " + std::to_string(b) + ")";
      if (bool(dut->lost_cc06h >> b & 1) != m.lost[b]) fail("lost differs" + bk);
      if (bool(dut->go_cc06h >> b & 1) != m.go[b]) fail("go differs" + bk);
      if (m.go[b] && unsigned(dut->gslot_cc06h >> (2 * b) & 3) != m.gsl[b]) fail("go slot differs" + bk);
    }
    for (unsigned b = 0; b != NFB; ++b) {
      ++checked;
      if (unsigned(dut->atk_cc06h >> (3 * b) & 7) != m.atk[b]) fail("taken count differs (buffer " + std::to_string(b) + ")");
    }
    ++checked;
    if (bool(dut->lvl_cc06h) != m.lvl) fail("level differs");
    for (unsigned s = 0; s != NS; ++s) {
      ++checked;
      if (bool(dut->sl_cc06h >> s & 1) != m.sl[s]) fail("slot " + std::to_string(s) + " lead differs: rtl " + std::to_string(dut->sl_cc06h >> s & 1));
    }
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  bool pct(unsigned p) { return below(100) < p; }
};

int run(const std::string &scenario, const char *vcd, const char *ctl, uint64_t seed) {
  Bench b(vcd);
  Gen g(0x7a2b + seed);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : 4000;
  // The banks' answers to come, by cycle.
  std::array<std::map<uint64_t, Ans>, NBK> sched;
  // The banks' acks to come, by cycle (a lookup each: never beside the
  // bank's own contracted answer, but beside its re-read or late answer).
  std::array<std::map<uint64_t, Ans>, NBK> ksched;
  auto busy = [&](unsigned k, uint64_t lo, uint64_t hi) {
    for (uint64_t c = lo; c <= hi; ++c)
      if (sched[k].count(c)) return true;
    return false;
  };
  // The fill buffers: 0 idle, 1 landing, 2 listed.
  struct Buf {
    unsigned st = 0, cnt = 0, wdone = 0;
    uint64_t at = 0;
    std::array<unsigned, LD> rid{};
  };
  std::array<Buf, NFB> fb;
  // Credits back to come, per slot.
  std::array<std::vector<uint64_t>, NS> ret;
  std::array<bool, NBK> want{}, old{};
  unsigned c_yield = 0;   // answers that yielded to a go's re-read
  for (unsigned i = 0; i < n; ++i) {
    const uint64_t now = i;
    // How busy: idle none; medium about a third; high most; random, phases.
    const unsigned p = scenario == "idle"     ? 0
                       : scenario == "medium" ? 30
                       : scenario == "high"   ? 85
                                              : ((i / 700) % 3 == 0 ? 85 : (i / 700) % 3 == 1 ? 40 : 15);
    Model::In in;
    // The DUT's outputs this cycle (its flops), as its neighbours see them.
    std::array<bool, NS> launch{};
    for (unsigned s = 0; s != NS; ++s) launch[s] = b.dut->sv_cc06h >> s & 1;
    // A go seen now (G + 1): its re-read answers at G + 4 on its slot.
    for (unsigned k = 0; k != NBK; ++k)
      if (b.dut->go_cc06h >> k & 1) {
        Ans a;
        a.v = true;
        a.slot = unsigned(b.dut->gslot_cc06h >> (2 * k) & 3);
        a.rid = g.below(1u << WI);
        // The go wins its bank (MA rev 571 (4a)): an answer the bank owed
        // beside the re-read yields, and answers late on the first cycle
        // with none beside it (dcu_bctl's lookup, held behind the go).
        for (uint64_t c = now + 2; c <= now + 4; ++c) {
          auto it = sched[k].find(c);
          if (it == sched[k].end()) continue;
          Ans y = it->second;
          sched[k].erase(it);
          y.late = true;
          y.aged = g.pct(30);
          uint64_t d = now + 5;
          while (busy(k, d - 1, d + 1)) ++d;
          sched[k][d] = y;
          ++c_yield;
        }
        sched[k][now + 3] = a;
        if (g.pct(60)) want[k] = false;   // the park's next entry, or none
      }
    // ccv_miu_dcu_req's valids now: each a contracted answer at now + 4 on
    // its slot from a bank free then, or dropped.
    for (unsigned s = 0; s != NS; ++s) {
      in.rv[s] = p && g.pct(p * 3 / 4);
      if (!in.rv[s] || g.pct(15)) continue;
      const unsigned k0 = g.below(NBK);
      if (g.pct(25)) {   // a store that hits: its ack, a cycle after its lead
        for (unsigned d = 0; d != NBK; ++d) {
          const unsigned k = (k0 + d) % NBK;
          if (ksched[k].count(now + 4) || busy(k, now + 4, now + 4)) continue;
          Ans a;
          a.v = true;
          a.slot = s;
          a.rid = g.below(1u << WI);
          ksched[k][now + 4] = a;
          break;
        }
        continue;
      }
      for (unsigned d = 0; d != NBK; ++d) {
        const unsigned k = (k0 + d) % NBK;
        if (busy(k, now + 3, now + 5) || ksched[k].count(now + 4)) continue;
        Ans a;
        a.v = true;
        a.slot = s;
        a.rid = g.below(1u << WI);
        sched[k][now + 4] = a;
        break;
      }
    }
    // Late answers at now + 1, on banks free around it.
    for (unsigned k = 0; k != NBK; ++k) {
      if (!p || busy(k, now, now + 2) || !g.pct(p / 4)) continue;
      Ans a;
      a.v = a.late = true;
      a.aged = g.pct(30);
      a.slot = g.below(NS);
      a.rid = g.below(1u << WI);
      sched[k][now + 1] = a;
    }
    for (unsigned k = 0; k != NBK; ++k) {
      auto it = sched[k].find(now);
      if (it != sched[k].end()) in.a[k] = it->second;
      in.avl[k] = sched[k].count(now + 1);
      if (in.avl[k]) {
        const Ans &nx = sched[k].at(now + 1);
        in.aown[k] = !nx.late;
        in.aoslot[k] = nx.slot;
      } else if (rnd && g.pct(5)) {
        // dcu_bctl's lead is a superset (a lookup that misses): a lead
        // with no answer behind it, own-slot or not.
        in.avl[k] = true;
        in.aown[k] = g.pct(50);
        in.aoslot[k] = g.below(NS);
      } else {
        in.aoslot[k] = rnd ? g.below(NS) : 0;   // noise under no lead
      }
      // The ack lane: the lead a cycle ahead, with the store lookup's slot
      // on aoslot (dcu_bctl's D2 slot, beside a lead it never shares with an
      // own-slot one: bctl_store_no_answer).
      {
        auto it = ksched[k].find(now);
        if (it != ksched[k].end()) in.k[k] = it->second;
        auto nx = ksched[k].find(now + 1);
        if (nx != ksched[k].end()) {
          in.kl[k] = true;
          in.aown[k] = false;
          in.aoslot[k] = nx->second.slot;
        } else if (rnd && !in.aown[k] && g.pct(3)) {
          in.kl[k] = true;   // a store lookup that misses: a lead, no ack
        }
        ksched[k].erase(ksched[k].begin(), ksched[k].lower_bound(now + 1));
      }
      sched[k].erase(sched[k].begin(), sched[k].lower_bound(now + 1));
      // The park's want and old.
      if (!want[k] && p && g.pct(p / 6)) want[k] = true;
      old[k] = want[k] && (old[k] || g.pct(5));
      if (!want[k]) old[k] = false;
      in.want[k] = want[k];
      in.old[k] = old[k];
      // dcu_bctl's bkw and fhq: a booked write near, a held fill.
      in.bkw[k] = rnd && g.pct(8);
      in.fhq[k] = rnd && g.pct(4);
    }
    // The fill buffers.
    bool landed = false;
    for (unsigned k = 0; k != NFB; ++k) {
      Buf &x = fb[k];
      if (x.st == 0 && !landed && p && g.pct(p / 8)) {
        x.st = 1;
        x.at = now;
        x.cnt = 1 + g.below(LD);
        x.wdone = 2 + g.below(10);
        for (unsigned j = 0; j != LD; ++j) x.rid[j] = g.below(1u << WI);
        landed = true;
      }
      if (x.st == 1) {
        in.fpend = in.fpend || now == x.at;   // F alone (MA on DI-169 (a))
        in.bnl[k] = now == x.at + 1;
        if (now == x.at + 2) x.st = 2;
      }
      if (in.bnl[k]) in.fcnt[k] = x.cnt;
      if (x.st == 2) in.brid[k] = x.rid;
    }
    for (unsigned k = 0; k != NBK; ++k) in.fjunk[k] = g.pct(20) ? g.below(8) : 0;
    // MIU's credits back.
    for (unsigned s = 0; s != NS; ++s) {
      auto &r = ret[s];
      std::sort(r.begin(), r.end());
      if (!r.empty() && r.front() <= now) {
        in.crt[s] = true;
        r.erase(r.begin());
      }
    }
    // The counts given, as dcu_fill sees them this cycle.
    std::array<unsigned, NFB> shown_atk{};
    for (unsigned k = 0; k != NFB; ++k) shown_atk[k] = unsigned(b.dut->atk_cc06h >> (3 * k) & 7);
    b.step(in);
    if (ctl && b.fails) break;   // a control has diverged: stop before the RTL's assertions
    for (unsigned s = 0; s != NS; ++s)
      if (launch[s]) ret[s].push_back(now + 1);
    // After the edge: dcu_fill's count falls by the atk it was shown; a
    // listed buffer written and owing nothing frees.
    for (unsigned k = 0; k != NFB; ++k) {
      Buf &x = fb[k];
      if (x.st != 2) continue;
      const unsigned shown = x.cnt;
      if (shown == 0 && now >= x.at + 2 + x.wdone) {
        x.st = 0;
        continue;
      }
      x.cnt = shown - shown_atk[k];
    }
  }
  const Model &m = b.m;
  if (rnd && (!m.c_lost || !m.c_fill || !m.c_fill2 || !m.c_go || !m.c_aged || !m.c_lvl || !m.c_fblk || !m.c_credit ||
              !m.c_ack || !m.c_ackboth || !c_yield || !m.c_bkw)) {
    std::fprintf(stderr,
                 "rarb: coverage: lost %u, fill answers %u, two buffers a cycle %u, gos %u, aged %u, "
                 "short of credit %u, level %u, gos held by fills %u, acks %u, acks beside an answer %u, "
                 "answers yielding to a go %u, gos withheld by dcu_bctl %u\n",
                 m.c_lost, m.c_fill, m.c_fill2, m.c_go, m.c_aged, m.c_credit, m.c_lvl, m.c_fblk, m.c_ack, m.c_ackboth,
                 c_yield, m.c_bkw);
    ++b.fails;
  }
  const std::string tag = ctl ? std::string(" control ") + ctl + ":" : std::string(":");
  if (rnd)
    std::printf("rarb: bins: acks %u, acks beside their bank's answer %u, answers yielding to a go %u\n", m.c_ack,
                m.c_ackboth, c_yield);
  std::printf("rarb%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", tag.c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  const char *ctl = nullptr;
  uint64_t seed = 1;
  for (int i = 1; i < argc; ++i) {
    if (!std::strcmp(argv[i], "--control") && i + 1 < argc) ctl = argv[++i];
    else if (!std::strcmp(argv[i], "--seed") && i + 1 < argc) seed = std::strtoull(argv[++i], nullptr, 10);
    else if (!std::strcmp(argv[i], "--cg") && i + 2 < argc) {
      scenario = argv[++i];
      vcd = argv[++i];
    }
  }
  return run(scenario, vcd, ctl, seed);
}
