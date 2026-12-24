//===-- dcu_bctl.sv - DCU bank control: one bank's arbitration and predictor ===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, "MA's Phase 2", slice 1 (rev 83): the stage table's
//       D0 to D3 rows, "Bank arbitration", "LRU and the predictor", the
//       module partition's dcu_bctl row and the port budgets; slice 2 part 1
//       (rev 112): "Waits", the miss-wait entries and their retry, with
//       DI-34, DI-35 and DI-36 in the DI tab).
//
// One instance per bank (8). Slice 1's read lookups: the bank's arbitration
// and its every-other-cycle cadence, the lookup queue, the way predictor's
// fold table, the PLRU bits, the mispredict re-read, the entry credits
// (ent_ret) and the data SRAM's address, ce and we.
//
//   H+1  the leads: the lowest slot whose lead names this bank, flopped
//        (the pick, as dcu_btag's; CG-5).
//   D0 = H+2  the picked slot's set: its fold row read from the fold table,
//        and the payload (req_id, pa_fold, drop) taken from the channel's
//        wires as it lands, so each way's fold compare is made here. The
//        arbitration picks the owner of the H+3 access, in order: the
//        mispredict re-read; the queue's head once CCV_DCU_BANK_AGE old (the
//        head's deadline stored at its push, compared per entry, from flops
//        a cycle ahead); dcu_fix's access; this lead; then the oldest waiter.
//   D1 = H+3  the predicted way, the lowest whose fold matched, is picked. A
//        granted lookup addresses the SRAM with {set, predicted way}; ce is
//        cleared by drop and by no match (a miss), and the cycle is free
//        again. A lead that lost the bank waits for its tag result unless
//        dropped.
//   fix  dcu_fix's request is a lead (fxv) and, a cycle on, its payload (we,
//        address): it is pending until it wins a cycle, and its grant (fxg)
//        goes back from a flop.
//   D2 = H+4  btag's result: a hit on another way than the predicted one is
//        a mispredict and takes the H+5 access (due + 2). A hit updates the
//        set's PLRU bits (a cycle on, from flops: CG-5). A loser that hit
//        joins the hit FIFO (or takes the next access straight away when it
//        is empty). The lookup goes to dcu_mshr (dv, from flops; dcu_mshr
//        takes dcu_btag's hit beside it), unless this bank holds a miss-wait
//        waiter: then a miss waits here behind it (bank order).
//   D3      the answer carry: the access two cycles back gave a valid
//        answer (av: req_id, slot, late), from flops. dcu_mshr's outcome for
//        a miss: placed, or waiting with its cause.
//
// Slice 2's entries (DI-36): every lookup holds one of the bank's 16 queue
// entries (its MIU credit's) from D1 until it leaves, with the payload a
// retry needs (line, req_id, op, exclusive, fold). A hit leaves at D3; a
// miss leaves when dcu_mshr places it, or is marked miss-wait and joins the
// bank's miss-wait FIFO. The FIFO's head is offered to dcu_mshr's retry
// port (DI-35: rov and a 10-bit stamp of when it became head or last
// waited, its payload from flops), granted a cycle on, and its outcome comes
// at R+3: placed (it leaves) or waiting again (stamped anew). A credit goes
// back as an entry leaves: answered (a waiter's access, a granted hit at D2)
// or placed.
//
// The hit FIFO holds only hits: a loser's tag result is known before it
// waits, so a waiter reads its line's way without prediction. A queued
// lookup keeps that result, and keeps its queue entry (its line) until its
// access. Tag-stale marking (slice 2 part 1, increment B; DCU tab rev 148,
// "Lookups whose tags went stale"; DI-70): a fill's write at W marks every
// hit-FIFO entry naming its {set, way}, and so does the D2 lookup whose tag
// read came before a W but whose data read would come after it (a granted
// lookup read at D1, a W at its D0; a loser or a re-read, a W at D0 to D2).
// A stale lookup waits in the hit FIFO; at its head it asks dcu_btag for a
// tag read in a cycle no lead names the bank (xv, xs, xl, from flops), and
// at R+4 (R the read's H+1) a hit takes the new way and a miss leaves the
// hit FIFO for the miss-wait FIFO, a late miss (MA rev 222). A miss-wait
// whose line has been filled is MA's slice 2 part 1 rule, still to come.
//
// Stage tags: the bank's control state (grants, carries, the queue, PLRU,
// the credit count) is one stage, 04, as a queue's entries and count are
// (CCV-L23's own-stage state); the nets that compute its next value read it at
// its own stage. The lookup's own pipeline keeps the channel's stages
// (02 to 04). The fold table's write port is slice 2's; its tags are
// placeholders.
//
// The data SRAMs (DI-87 (1)(a), MA rev 302): the bank's 8 instances of
// ccv_common_sram_1rw, 512 x 137 (one (137,128) code word of each line
// each), sit here beside the flops that own their ce, we and address
// (CG-5), on one array clock gate (ccv_common_array_cg, MACRO-4) open on
// an access's edge and the next (a read's data edge, a write's busy one). Their wdata is the 5:1 select
// of DI-88: dcu_fill's 4 buffers (data and check bits) and dcu_fix's line,
// wired straight in and selected by this module's own grant flops (gfd,
// wfb, gxg). Their rdata leaves for dcu_bdat's flop behind the macro (a
// macro launch), with the read's lead (rd, at D1) and its row (rrow, a
// flop, at D2).
//
// Stores (DI-188, MA rev 513; DI-189): a store's kind lands at D1 (st).
// A store lead never wins at D0: it keeps its access (a read nobody uses,
// DI-189 (5)) and waits as a loser in the queue with its store bit (kq,
// kp, kd2). Its store read is the waiter's grant, taken only while
// dcu_bord can book its write (bk, from bord's flops); the grant drives sg
// at G and the line and std index (sga, sgi) a cycle later, which bord
// books. A store answers nothing on the response path: its ack leaves on
// its own lane at D2 (sal, the lead; sav, srid, sslot), for dcu_rarb.
// The lead compare (lblk) holds a lead behind any older same-set store:
// one queued (any entry), parked (pq), at D1 or D2, at its read's G or G+1,
// or booked in bord (bkl, bks); bctl_lead_order asserts it on what
// answers, and the CCV_CTL_BCTL_LEAD_BYPASS control (lead_bypass) drops the
// queue's term. The compare is flopped (lbk; DI-190 (A), MA rev 516): a
// held lead takes its D0 access and is cancelled at D1, answering nothing
// (bctl_store_no_answer's hl term) and waiting as a loser with no store bit.
// The G+1 terms (sgv, sga) are the bank's own-stage state, as the queue is.
// The head's store terms are read from the queue's flops (kq at qh), so the
// next head's are ready the cycle after a pop.
//
// The booked write (DI-188; the bank order, DCU tab: booked write, held
// fill, mispredict re-read, aged waiter): dcu_bord's bh (W - 2) grants
// nothing, so the access at W - 1 is free; its bw (W - 1) grants the
// booked write the access at W (gb), at bord's {set, way} (bwa) with
// dcu_bstm's line (bmd); the merge read's UE (mue) withholds ce and we and
// the slot is still spent. A mispredict whose re-read meets bh or bw, or a
// held fill's grant (MA rev 565: the held fill goes ahead of the re-read),
// waits in one hold flop (mph, DI-240 (a1)) and takes the first free cycle
// no held fill takes, ahead of every other waiter: nothing else is granted
// while it waits, so its address (ra, written at the mispredict) holds.
// bctl_book_free asserts no other access meets the write; the
// CCV_CTL_BCTL_REREAD_BOOK control lets the re-read ignore the booking and
// CCV_CTL_BCTL_REREAD_HELD the held fill.
// A store read also waits while dcu_park holds an entry past its wait
// (pold, MA rev 569 (4c), rev 467 (3)); bctl_old_store asserts none goes,
// and CCV_CTL_BCTL_PARK_OLD_STORES lets it go (the model's park-old-stores).
// The store-read hold (MA rev 575): a younger store never writes a line an
// older load's parked answer re-reads. A store read waits while any late
// answer of this bank (a load waiter or a re-read) is between its access
// and its rarb decision on the store's set (hz: G+1 to D3; MA rev 578 (3):
// the set compared a cycle early into a hold flop, a head being written
// held a cycle; a superset of the same line; the model's
// CCV_DCU_STORE_HOLD=3).
// bctl_store_hold asserts none goes, and CCV_CTL_BCTL_STORE_NOHOLD lets it
// go (the model's dcu-store-nohold): the assertion catches it, and with
// assertions off the bench's value model does.
// The park's re-read (MA revs 565-577): dcu_park's want (pkw) holds every
// other access off the bank (pwh) until dcu_rarb's go (pkg) at G+1, which
// takes the access at G+2 (gp) with the entry dcu_park sends (pks, pkr_*).
// A fill held past KH (fhq) releases the hold and withholds the go; so does
// a booked write's window (bkw, G-1 to G+1). The re-read answers to rarb
// as an av that no park ever parks (op: pav excludes it), and its answer
// does not hold a store read (hz). bctl_park_go_free asserts the go meets
// no access, booking or write; CCV_CTL_BCTL_PARK_UNHELD lets the want hold
// nothing (park-unheld).
// The booked write's pin check (MA rev 571 (4b)): dcu_bord's bha, the
// write's {set, way} at W - 2, flopped here by this module's own bh copy
// (sgd's last) into keep copies, wck at W - 1, and dcu_park's answer (wpin)
// at W. bctl_wpin_store asserts no booked write meets a pinned line (the
// model holds a store on a parked line, dcu_pin_wait_store; the probe's
// half, dcu_pin_wait_prb, comes with dcu_prb). CCV_CTL_BCTL_WCK_IGNORED
// sends a fixed check, so the write's line is never the one checked.
// The store read's pin check (MA rev 578 (4)): ga's set (sck, a keep copy
// of ga's) goes to dcu_park, whose answer a cycle on (spin, its flop) names
// the ways of that set a parked or staging answer pins; a store read waits
// while ga's way is one (picked by ga's way, a flop), and the cycle after ga
// loads (gl: the answer is still the old set's), so its write never meets a
// pinned line (bctl_wpin_store). sck leaves from a flop: the early hold's
// mux (shs) is 18.7 NGD from flops, over a port's 12. CCV_CTL_BCTL_STORE_NOPIN ignores
// spin (store-nopin): the write's own way pinned, the assertion fires.
//
// The reference is the DCU model's bank (sim/dcu/dcu_core.cpp, schedule()
// and serveLook()), and test/dcu/bctl_tb.cpp holds this module to a value
// model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_bctl #(
  parameter  int SLOTS = 4,                                          // ccv_miu_dcu_req slots
  parameter  int NB    = $clog2(ccv_params_pkg::CCV_DCU_BANKS),      // bank bits, 3
  parameter  int WS    = ccv_prov_pkg::CCV_W_DCU_SET,                // set index, 9
  parameter  int WAYS  = ccv_prov_pkg::CCV_DCU_WAYS,                 // 8
  parameter  int WI    = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,          // req_id, 6
  parameter  int WF    = ccv_prov_pkg::CCV_DCU_WAYPRED_BITS,       // fold bits
  parameter  int QD    = ccv_prov_pkg::CCV_DCU_BANK_QDEPTH,        // queue, 16
  parameter  int AGE   = ccv_prov_pkg::CCV_DCU_BANK_AGE,           // 16
  parameter  int WA    = ccv_prov_pkg::CCV_P_W_PA,                   // PA, 48
  parameter  int WO    = $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES),     // line offset, 7
  parameter  int WC    = ccv_prelim_pkg::CCV_L_W_COH_OP,             // coh_op, 4
  parameter  int WST   = 4,                                          // store-data index
  parameter  int WRS   = 10,                                         // retry stamp (DI-35)
  parameter  int NFB   = ccv_params_pkg::CCV_CREDIT_DEPTH,           // fill buffers, 4
  // The port's credits: the round trip, 4 = a lead at c, its write at c+2
  // at the earliest, fwcr at c+3, the driver's flopped credit usable at c+4,
  // so a lead every cycle (DI-46). Two of them are always outside the
  // queue (a lead's cycle and its payload's; the return's pulse and the
  // driver's flop), so the queue holds PC - 2 entries.
  parameter  int PC    = 4,
  parameter  int GAP   = ccv_prov_pkg::CCV_DCU_GAP,                  // dcu_bord's read to write
  localparam int PD    = PC - 2,
  localparam int NWB   = 2,                                          // writeback buffers (dcu_wb, DI-21)
  localparam int WL    = WA - WO,                                    // line, 41
  localparam int WB    = NB,                                         // bank index, 3
  localparam int NBK   = 1 << NB,                                     // banks, 8
  localparam int WR    = WS - NB,                                    // set in the bank, 6
  localparam int NSET  = 1 << WR,                                    // 64
  localparam int WWY   = WAYS > 1 ? $clog2(WAYS) : 1,                // 3
  localparam int WSL   = SLOTS > 1 ? $clog2(SLOTS) : 1,              // 2
  localparam int WQ    = $clog2(QD),                                 // 4
  localparam int WTS   = 8,                                          // age stamp
  localparam int NPL   = WAYS - 1,                                   // PLRU bits a set, 7
  localparam int WFE   = WF + 1,                                     // fold entry: valid, fold
  localparam int WFB   = NFB > 1 ? $clog2(NFB) : 1,                  // fill buffer index, 2
  localparam int NFW   = NFB,                                        // fill writes a bank holds
  localparam int KH    = ccv_prov_pkg::CCV_DCU_FILL_AGE,             // DI-37's hold, 4
  localparam int NI    = 8,                                          // data SRAMs a bank
  localparam int KD    = 128,                                        // data bits a code word
  localparam int RC    = $clog2(KD + $clog2(KD) + 1) + 1,            // check bits a code word, 9
  localparam int CWD   = KD + RC,                                    // SRAM word, 137
  localparam int WEB   = ccv_prov_pkg::CCV_P_W_REQ_DCU_MLC - WB      // a miss entry (dcu_mshr's), 4
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  input  logic [NB-1:0]          bank_cr00h,     // the strap: this bank's index, tied in the parent (MA 649, IN-138)
  // H+1: the channel's leads, each slot's valid and its set's bank bits.
  input  logic [SLOTS-1:0]       rv_cc01h,
  input  logic [SLOTS*NB-1:0]    lsb_cc01h,
  // D0: each slot's set, from its dcu_cap.
  input  logic [SLOTS*WS-1:0]    lsi_cc02h,
  // D0: each slot's payload on the channel's wires (dcu_cap captures them
  // beside): req_id, pa_fold, drop.
  input  logic [SLOTS*WI-1:0]    rid_cc02h,
  input  logic [SLOTS*WF-1:0]    fold_cc02h,
  input  logic [SLOTS-1:0]       drop_cc02h,
  // D1: the payload a retry needs (slice 2, DI-34 (3)), from each slot's
  // dcu_cap flops: the line, pa_fold, coh_op and exclusive_req, kept in the
  // lookup's queue entry.
  input  logic [SLOTS*WL-1:0]    pa_cc03h,
  input  logic [SLOTS*WF-1:0]    fold_cc03h,
  input  logic [SLOTS*WC-1:0]    coh_cc03h,
  input  logic [SLOTS-1:0]       excl_cc03h,
  // D2: the lookup's tag result, from dcu_btag.
  input  logic                   hit_cc04h,
  input  logic [WAYS-1:0]        way_cc04h,      // one-hot
  // dcu_fix's access (one CE rewrite's read or write), from its flops: fxv a
  // one-cycle lead, its payload a cycle on; the next only after fxg.
  input  logic                   fxv_cc03h,
  input  logic                   fxw_cc04h,      // the write
  input  logic [WR+WWY-1:0]      fxa_cc04h,      // {set, way}
  // The fold table's write port (part 4's invalidations): fwe a cycle
  // ahead of its payload, under PD credits (DI-46, MA rev 193): a lead spends
  // one, and fwcr returns it, a pulse the cycle after the entry's write.
  input  logic                   fwe_cc00h,
  input  logic [WR-1:0]          fws_cc01h,
  input  logic [WWY-1:0]         fwy_cc01h,
  input  logic [WF-1:0]          fwf_cc01h,
  output logic                   fwcr_cc03h,
  // A fill's bank write request (DI-39, MA rev 177): its lead at F+1 from
  // dcu_mshr's F read (the valid and the bank, one hot), its payload at F+2
  // from dcu_mshr's flops (the line's set in the bank, PA[15:10] of fwpa,
  // and the fold) and dcu_fill's (the buffer).
  input  logic                   flv_cc03h,
  input  logic [NBK-1:0]          fbk_cc03h,
  input  logic [WR-1:0]          fls_cc03h,      // its set, dcu_mshr's F+1 read (dcu_park's fls; DI-158)
  input  logic [WR-1:0]          fwset_cc03h,
  input  logic [WF-1:0]          fwfold_cc03h,
  input  logic [WFB-1:0]         fwb_cc03h,
  // The fill's write, this cycle's access (W): the buffer whose line the
  // SRAM takes (dcu_bdat's select) and which dcu_fill marks written.
  output logic                   wdv_cc04h,
  output logic [WFB-1:0]         wdb_cc04h,
  // The data SRAMs (below): {set, way}, ce and we, this cycle's access.
  output logic [WR+WWY-1:0]      sa_cc04h,
  output logic                   ce_cc04h,
  output logic                   we_cc04h,
  output logic                   fxg_cc04h,      // this cycle's access is dcu_fix's
  // The data SRAMs' write sources (DI-88): dcu_fill's buffers (buffer b's
  // code word i at data [(b*NI + i)*KD +: KD], check [(b*NI + i)*RC +: RC])
  // and dcu_fix's line (code word i at [i*CWD +: CWD] = {check, data}).
  input  logic [NFB*NI*KD-1:0]   fbd_cc04h,
  input  logic [NFB*NI*RC-1:0]   fbc_cc04h,
  input  logic [NI*CWD-1:0]      fxd_cc04h,
  // dcu_bdat: the read's lead (D1), its row (D2, a flop) and the SRAMs'
  // word (D3, code word i at [i*CWD +: CWD] = {check, data}).
  output logic                   rd_cc04h,
  output logic [WR+WWY-1:0]      rrow_cc05h,
  output logic [NI*CWD-1:0]      rdata_cc06h,
  // D3: the access two cycles back answered (or missed).
  output logic                   av_cc04h,
  output logic [WI-1:0]          arid_cc04h,
  output logic [WSL-1:0]         aslot_cc04h,
  output logic                   alate_cc04h,    // not its contracted slot
  output logic                   aage_cc04h,     // a late answer CCV_DCU_BANK_AGE old at its launch
  // D2, from flops, for dcu_rarb's lead of dcu_rslot's (DI-149, MA rev
  // 457): an answer may come next cycle (a superset of av a cycle on), and
  // of those, a lookup's on its own slot, with that slot.
  output logic                   avl_cc04h,
  output logic                   aown_cc04h,
  output logic [WSL-1:0]         aoslot_cc04h,
  // D2: the lookup at D2, not dropped, for dcu_mshr (which takes dcu_btag's
  // hit beside it: a miss is dv && !hit), unless this bank holds a
  // miss-wait waiter, behind which it waits here (bank order).
  output logic                   dv_cc04h,
  output logic [WSL-1:0]         mslot_cc04h,
  // D3: dcu_mshr's outcome for this bank (its D2 lookup's or its retry's).
  input  logic                   ov_cc04h,
  input  logic                   owait_cc04h,
  input  logic [1:0]             owhy_cc04h,     // 0 no entry, 1 list full, 2 filled, 3 bank order
  // The retry (DI-35): the offer of the bank's oldest miss-wait waiter, its
  // grant a cycle on, and its payload from flops while offered.
  output logic                   rov_cc04h,
  output logic [WRS-1:0]         rstp_cc04h,
  input  logic                   rgv_cc04h,
  input  logic [WB-1:0]          rgb_cc04h,
  output logic [WL-1:0]          rpa_cc04h,
  output logic [WI-1:0]          rrid_cc04h,
  output logic [1:0]             rop_cc04h,      // 0 read, 1 atomic, 2 store
  output logic                   rexcl_cc04h,
  output logic [WF-1:0]          rfold_cc04h,
  output logic [WST-1:0]         rsti_cc04h,
  // Part 3's stores (DI-189): the D1 store's store-data entry (dcu_bstd's
  // allocation); from dcu_bord's flops, a store read may take the access
  // after next (bk0 with no store read granted now, bk1 with one; flopped
  // here, DI-190 (C)) and the live bookings' sets, G + 2 to W (bkl, bks;
  // flopped here, so seen G + 3 to W + 1, G + 2 by this module's own term).
  input  logic [WST-1:0]         sti_cc03h,
  input  logic                   bk0_cc04h,
  input  logic                   bk1_cc04h,
  input  logic [1:0]             bkl_cc04h,
  input  logic [2*WR-1:0]        bks_cc04h,
  // The booked write (DI-188, DI-240), from dcu_bord's flops: bh at W - 2
  // (the next access stays free), bw at W - 1 (the booked write takes the
  // next access) with its {set, way} (bwa, held through W); its line from
  // dcu_bstm's flop (bmd, held until the next merge) and the merge read's
  // UE (mue, at W - 1), which withholds the write while the slot is spent.
  input  logic                   bh_cc04h,
  input  logic                   bw_cc04h,
  input  logic [WR+WWY-1:0]      bwa_cc04h,
  input  logic [NI*CWD-1:0]      bmd_cc04h,
  input  logic                   mue_cc04h,
  // A store read's access (G), then its {set, way} and entry (G + 1), for
  // dcu_bord's booking.
  output logic                   sg_cc04h,
  output logic [WR+WWY-1:0]      sga_cc04h,
  output logic [WST-1:0]         sgi_cc04h,
  // The store ack's lane (DI-189 (6), MA rev 514 (6)): a store at D2 (the
  // lead, a superset of the ack a cycle on); D3's ack, hit 1 and no data, on
  // its own slot. An ack carries no data (MIU's contract for a store hit's
  // answer on ccv_dcu_miu_rsp: hit, req_id, slot; read_data and its check,
  // CE and UE bits unused), so everything MIU reads of an ack comes from
  // this lane's own flops (sav, srid, sslot), never the bank's shared
  // answer payload; the store read's own CE and UE are dcu_bstm's.
  output logic                   sal_cc04h,
  output logic                   sav_cc04h,
  output logic [WI-1:0]          srid_cc04h,
  output logic [WSL-1:0]         sslot_cc04h,
  // An entry credit back to MIU (ccv_dcu_miu_cred's ent_ret for this bank).
  output logic                   ent_ret_cc04h,
  // The relook (DI-70): the stale head's ask to dcu_btag, held until taken,
  // and its set and line, from flops while it asks and reads.
  output logic                   xv_cc04h,       // (btag reads them as its relook stages 01-03)
  output logic [WR-1:0]          xs_cc04h,
  output logic [WL-1:0]          xl_cc04h,
  // The fill's tag RMW (DI-25; MA rev 234, coupled as MA ruled on DI-72,
  // rev 239, the take split as ruled on DI-73, rev 240): a fill is granted
  // only when dcu_btag's port is free (no lead names the bank, no relook
  // asks). The offer (mc) is the write group's gate, from flops, a cycle
  // that may grant; dcu_btag takes it on the same port test, and at W the
  // grant is confirmed (mw) with its set and way, all from flops. dcu_btag
  // reads at W and writes at W+1 if confirmed; a take not granted is a
  // spare read.
  output logic                   mc_cc04h,       // (btag reads it as its RMW stage 01,
  output logic                   mw_cc04h,       //  these as 02)
  output logic [WR-1:0]          ms_cc04h,
  output logic [WWY-1:0]         mwy_cc04h,
  // dcu_park (DI-142, MA rev 451; DI-155, MA rev 461-462), from its flops
  // and to it from this module's: the cap (k of the bank's answers parked,
  // CE entries counted), read at the arbitration a cycle ahead of the
  // access; the answer valid for the park (D3: every answer but a park
  // re-read's, DI-155 (3)) and the answer's descriptor a cycle on (D4: the
  // row it read, its req_id, and its flags: a bank answer is a hit, never an
  // MLC miss, and ownership_granted waits for DI-151).
  input  logic                   pcap_cc04h,
  // dcu_park's old bit (MA rev 569 (4c), rev 467 (3)): an entry parked past
  // its wait blocks new store reads on this bank until its go; from a keep
  // copy of park's old_q, arrival 0.
  input  logic                   pold_cc04h,
  // The booked write's pin check (MA rev 571 (4b)): its {set, way} at W - 2
  // from dcu_bord's keep-copied flop (bha, arrival 0); the check to dcu_park
  // at W - 1 (wck, set and way, from keep copies) and its answer at W (wpin,
  // dcu_park's flop: the line is a parked answer's).
  input  logic [WR+WWY-1:0]      bha_cc04h,
  output logic [WR-1:0]          wck_set_cc04h,
  output logic [WWY-1:0]         wck_way_cc04h,
  input  logic                   wpin_cc04h,
  // The store read's pin check (MA rev 578 (4)): ga's set (sck, a keep
  // copy) and dcu_park's answer a cycle on (spin, its flop: the set's
  // pinned ways).
  output logic [WR-1:0]          sck_set_cc04h,
  input  logic [WAYS-1:0]        spin_cc04h,
  // The park re-read (MA rev 571, 576-579): dcu_park's want (pkw, its
  // flop), dcu_rarb's go for this bank a cycle after its decision (pkg) with
  // the slot it promised (pks), and the request (pkr_*, park's flops, held
  // until a cycle after the go), all arrival 0. At G (want, no go last
  // cycle, no held fill) the next access stays free (the want hold); at G + 1
  // the go grants the access at G + 2, the park answer's (alate clear, not
  // for park: pav excludes it). To rarb as data on its go, from this
  // module's flops: bkw (a booked write's access within G + 1 to G + 3) and
  // fhq (a fill held past its hold), either of which withholds the go.
  input  logic                   pkw_cc04h,
  input  logic                   pkg_cc04h,
  input  logic [WSL-1:0]         pks_cc04h,
  input  logic [WR-1:0]          pkr_set_cc04h,
  input  logic [WWY-1:0]         pkr_way_cc04h,
  input  logic [WI-1:0]          pkr_rid_cc04h,
  output logic                   bkw_cc04h,
  output logic                   fhq_cc04h,
  output logic                   pav_cc04h,
  output logic [WR-1:0]          ds_set_cc06h,
  output logic [WWY-1:0]         ds_way_cc06h,
  output logic [WI-1:0]          ds_rid_cc04h,
  output logic                   ds_hit_cc04h,
  output logic                   ds_og_cc04h,
  output logic                   ds_miss_cc04h,
  // The pin check of the victim's snapshot (DI-155 (1); DI-157, MA rev
  // 464): the set of the slot the snapshot after next may take, from a
  // flop, and a cycle on dcu_park's answer, the set's pinned ways (a parked
  // answer's line), which the snapshot takes into the reservations, so the
  // victim skips them. A new fill's set goes to dcu_park from dcu_mshr's
  // F+1 lead, not from here: that cycle's check is the payload's.
  output logic [WR-1:0]          vck_set_cc04h,
  input  logic [WAYS-1:0]        vpin_cc04h,
  // The prefetcher (DI-232; MA-70, MA rev 539 and 557). dcu_pf_bq's head
  // for this bank (its flops) and the take of it a cycle after the ask
  // (pop, from a flop). The check shares the relook's port (xv, xs, xl):
  // dcu_mshr's K lead at R+2 (kl) and the line and held bit at R+3, its D2
  // (kpa, khd), from flops. pu: the lookup at D2 is a demand's (dcu_btag
  // clears the hit way's prefetch bit if it hit). dcu_pfcfg's INSERT_LRU
  // and a fill's prefetch bit (dcu_mshr's F+2 payload, with fwfold): such
  // a fill leaves the set's PLRU bits as they are. wbpa and wblv:
  // dcu_wb's buffers' lines and live bits (its keep-copied flops, at 0.0
  // NGD: MA rev 568, on DI-245); a check's line live there is held (khd).
  input  logic                   phv_cc04h,
  input  logic [WL-1:0]          phla_cc04h,
  output logic                   ppop_cc04h,
  output logic                   kl_cc04h,
  output logic [WL-1:0]          kpa_cc04h,
  output logic                   khd_cc04h,
  output logic                   pu_cc04h,
  input  logic                   ilru_cc04h,
  input  logic                   fwpf_cc03h,
  input  logic [NWB*WL-1:0]      wbpa_cc04h,
  input  logic [NWB-1:0]         wblv_cc04h,
  // The EvictR (DI-256, MA rev 591): a fill slot whose victim is a valid
  // line reads its row's dirty bits from dcu_bord (rv, rs: rvp here is the
  // check's lead, |vs, and dcu_bord adds a fill's own lead, which it takes
  // from dcu_mshr; rvs its set a cycle on), whose answer (vdr, the set's 8
  // bits, from its flop) lands a cycle after the victim's pick (V + 1, lag
  // 1). A dirty victim is read into a dcu_wb buffer before its fill writes:
  // ewt (from a flop) while one waits with no offer, wof (dcu_wb's flop) its
  // offer, held until the read; the read (vr, the grant flop, G) and its
  // entry a cycle on ({bank, entry}: vent, from flops; the slot's entry,
  // fwent beside fwfold). evr tells dcu_bdat the read is the EvictR's,
  // whose CE and UE are dcu_wb's to raise. CCV_CTL_BCTL_CLEAN_VICTIM
  // takes every victim as clean (clean_victim: a dirty victim's fill writes
  // with no read before it).
  input  logic [WAYS-1:0]        vdr_cc04h,
  input  logic                   wof_cc04h,
  input  logic [WEB-1:0]         fwent_cc03h,
  output logic                   ewt_cc04h,
  output logic                   vr_cc04h,
  output logic                   evr_cc04h,
  output logic [WB+WEB-1:0]      vent_cc04h,
  output logic                   rvp_cc04h,
  output logic [WR-1:0]          rvs_cc04h
);

`ifdef CCV_CTL_BCTL_PARK_OLD_STORES
  localparam bit POS = 1'b1;       // the control build: old ignored (park-old-stores)
`else
  localparam bit POS = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_WCK_IGNORED
  localparam bit WCKI = 1'b1;      // the control build: the write's line never checked (wck ignored)
`else
  localparam bit WCKI = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_STORE_NOPIN
  localparam bit SPI = 1'b1;       // the control build: a store read never held for a pinned line (store-nopin)
`else
  localparam bit SPI = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_STORE_NOBOOK
  localparam bit SNB = 1'b1;       // the control build: a store read never held for bord's book (store-nobook)
`else
  localparam bit SNB = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_MUE_IGNORED
  localparam bit MUEI = 1'b1;      // the control build: the merge read's UE never withholds the write (mue-ignored)
`else
  localparam bit MUEI = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_NOCAP
  localparam bit NCAP = 1'b1;      // the control build: park's cap never holds a lookup (nocap)
`else
  localparam bit NCAP = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_STORE_NOHOLD
  localparam bit SNH = 1'b1;       // the control build: a store read never held (store-nohold)
`else
  localparam bit SNH = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_CLEAN_VICTIM
  localparam bit CLV = 1'b1;       // the control build: every victim taken as clean (clean_victim)
`else
  localparam bit CLV = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_KHD0
  localparam bit KHD0 = 1'b1;      // the control build: khd tied to 0 (khd0)
`else
  localparam bit KHD0 = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_NOVF
  localparam bit NOVF = 1'b1;      // the control build: no victim hold on khd (novf)
`else
  localparam bit NOVF = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_NOSTALE
  localparam bit NOSTALE = 1'b1;   // the control build: no tag-stale marking
`else
  localparam bit NOSTALE = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_NARROW
  localparam bit NARROW = 1'b1;    // the control build: the stale window W alone
`else
  localparam bit NARROW = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_VICTIM_HIT_PARKS
  localparam bit NPON = 1'b0;      // the control build: reads on a fill's victim answer (and may park)
`else
  localparam bit NPON = 1'b1;
`endif
`ifdef CCV_CTL_BCTL_LEAD_BYPASS
  localparam bit LBYP = 1'b1;      // the control build: the lead's compare skips the hit FIFO (bord-lead-bypass)
`else
  localparam bit LBYP = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_NO_G2
  localparam bit NOG2 = 1'b1;      // the control build: the lead compare's G + 2 term dropped (no-g2)
`else
  localparam bit NOG2 = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_STORE_ANSWER
  localparam bit SANS = 1'b1;      // the control build: a store lead's kept access answers (store-answer)
`else
  localparam bit SANS = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_NO_NSD
  localparam bit NONSD = 1'b1;     // the control build: a loser in the window at its D2 queued fresh (no-nsd)
`else
  localparam bit NONSD = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_PAY_NOHOLD
  localparam bit PNH = 1'b1;       // the control build: a payload snapshots past an older same-set waiter (pay-nohold)
`else
  localparam bit PNH = 1'b0;
`endif
`ifdef CCV_CTL_BCTL_MC_MARK
  localparam bit MCMARK = 1'b1;    // the control build: stale marks on every take, spare ones too
`else
  localparam bit MCMARK = 1'b0;
`endif

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // A set in the bank, predecoded: one-hot halves, {upper, lower} (DI-43's
  // snapshot selects its row by them: an AND of two 8-wide selects, not a
  // 6-bit compare fanned out to 64 rows).
  localparam int WRL = WR - WR / 2, WRH = WR / 2, NRL = 1 << WRL, NRH = 1 << WRH;
  localparam int NSP = NRH + NRL;
  function automatic logic [NSP-1:0] pdec(input logic [WR-1:0] s);
    pdec = '0;
    for (int h = 0; h < NRH; h++) pdec[NRL + h] = s >> WRL == WR'(h);
    for (int l = 0; l < NRL; l++) pdec[l] = s[WRL-1:0] == WRL'(l);
  endfunction
  function automatic logic psame(input logic [NSP-1:0] a, input logic [NSP-1:0] b);
    psame = |(a[NSP-1:NRL] & b[NSP-1:NRL]) && |(a[NRL-1:0] & b[NRL-1:0]);
  endfunction

  function automatic logic [WWY-1:0] enc(input logic [WAYS-1:0] oh);
    enc = '0;
    for (int w = 0; w < WAYS; w++) if (oh[w]) enc = enc | WWY'(w);
  endfunction

  // ---- H+1: the lowest slot whose lead names this bank --------------------
  // The strap's one-hot, for fbk's pick: from the strap alone, so no start
  // point reaches it (IN-138).
  logic [NBK-1:0] bkoh_cr00h;
  assign bkoh_cr00h = NBK'(1) << bank_cr00h;
  logic [SLOTS-1:0] nm_cc01h, pk_cc01h;
  always_comb begin
    for (int s = 0; s < SLOTS; s++)
      nm_cc01h[s] = rv_cc01h[s] && lsb_cc01h[s*NB +: NB] == bank_cr00h;
    for (int s = 0; s < SLOTS; s++) begin
      pk_cc01h[s] = nm_cc01h[s];
      for (int j = 0; j < s; j++) pk_cc01h[s] = pk_cc01h[s] && !nm_cc01h[j];
    end
  end

  // The pick, captured every cycle (an interface lead: CG-5, waived "lead"),
  // with a copy (keep) that selects the set alone: the set's path, through
  // the fold table's 64:1 row select and the compare, is D0's longest.
  (* keep *) logic [SLOTS-1:0] pk_q_cc02h;
  (* keep *) logic [SLOTS-1:0] pks_q_cc02h;
  (* keep *) logic [SLOTS-1:0] pkt_q_cc02h;     // the fold row's upper ways' copy
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      pk_q_cc02h  <= '0;
      pks_q_cc02h <= '0;
      pkt_q_cc02h <= '0;
    end else begin
      pk_q_cc02h  <= pk_cc01h;
      pks_q_cc02h <= pk_cc01h;
      pkt_q_cc02h <= pk_cc01h;
    end
  end

  // ---- the fold table's write port (slice 2) --------------------------------
  logic fwe_q_cc01h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) fwe_q_cc01h <= 1'b0;
    else          fwe_q_cc01h <= fwe_cc00h;
  end
  // The port's writes wait in PD entries, a shift queue whose head (entry
  // 0) writes in any cycle the fill does not (DI-46): its payload captured
  // from the pins under its lead's flop, into the first entry free once the
  // head has gone.
  logic [PD-1:0]   pv_q_cc02h;
  logic [WR-1:0]   pes_q_cc02h [PD];
  logic [WWY-1:0]  pey_q_cc02h [PD];
  logic [WF-1:0]   pef_q_cc02h [PD];
  (* keep *) logic gfa_q_cc04h;      // the fill's write (W), below
  // The EvictR's read (G, DI-256): acc's, mc's, and the ports' (vr, evr)
  (* keep *) logic gev_q_cc04h, gevm_q_cc04h, gevo_q_cc04h, gevr_q_cc04h;
  (* keep *) logic gfam_q_cc04h;     // its copy for mc's cone (NGD-7)
  (* keep *) logic gfar_q_cc04h;     // its copy for the reservations (rhv; NGD-1: gfa drove 79 loads)
  (* keep *) logic gfs_q_cc04h;      // the same, for tag-stale marking (DI-70)
  (* keep *) logic [WQ-1:0] qhs_q_cc04h;   // the queue's head, the same, for its stale flag
  logic            pw_cc02h;         // the head writes now
`ifdef CCV_CTL_BCTL_PORT_NOWAIT
  assign pw_cc02h = pv_q_cc02h[0];   // the control: the head writes over the fill's
`else
  assign pw_cc02h = pv_q_cc02h[0] && !gfa_q_cc04h;
`endif
  logic [PD-1:0]   pvs_cc02h, pin_cc02h;
  always_comb begin
    pvs_cc02h = pw_cc02h ? pv_q_cc02h >> 1 : pv_q_cc02h;
    // The lowest free entry (the queue fills from 0; PD >= 2).
    pin_cc02h = {PD{fwe_q_cc01h}} & ~pvs_cc02h & {pvs_cc02h[PD-2:0], 1'b1};
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) pv_q_cc02h <= '0;
    else          pv_q_cc02h <= pvs_cc02h | pin_cc02h;
  end
  for (genvar i = 0; i < PD; i++) begin : g_pe
    logic pe_en_cc02h;
    if (i + 1 < PD) begin : g_sh
      assign pe_en_cc02h = pin_cc02h[i] || (pw_cc02h && pv_q_cc02h[i+1]);
      always_ff @(posedge dcu_core_clk) begin
        if (pe_en_cc02h) begin
          pes_q_cc02h[i] <= pin_cc02h[i] ? fws_cc01h : pes_q_cc02h[i+1];
          pey_q_cc02h[i] <= pin_cc02h[i] ? fwy_cc01h : pey_q_cc02h[i+1];
          pef_q_cc02h[i] <= pin_cc02h[i] ? fwf_cc01h : pef_q_cc02h[i+1];
        end
      end
    end else begin : g_last
      assign pe_en_cc02h = pin_cc02h[i];
      always_ff @(posedge dcu_core_clk) begin
        if (pe_en_cc02h) begin
          pes_q_cc02h[i] <= fws_cc01h;
          pey_q_cc02h[i] <= fwy_cc01h;
          pef_q_cc02h[i] <= fwf_cc01h;
        end
      end
    end
  end
  // The credit's return: the cycle after the entry's write.
  logic fwcr_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) fwcr_q_cc03h <= 1'b0;
    else          fwcr_q_cc03h <= pw_cc02h;
  end
  assign fwcr_cc03h = fwcr_q_cc03h;
  // The port holds an entry next cycle (the fill's grant now yields to it).
  logic pwn_cc02h;
  assign pwn_cc02h = |pvs_cc02h || fwe_q_cc01h;

  // The fold table: per set, each way's {valid, fold}. A row is one clock
  // gate (8 x WFE flops), written by a fill at W (from this module's flops,
  // below; ahead of the port, which the bench preloads through and which
  // part 4's invalidations take), cleared by reset.
  // The row is the gate: a fill clocks its set's 8 x WFE flops and changes
  // one way's, the others written back through a mask (an AND-OR, not a
  // per-way hold, which synthesis would split into gates of WFE flops).
  logic [WAYS*WFE-1:0] ft_q_cc03h [NSET];
  logic [WAYS*WFE-1:0] fm_cc02h, fv_cc02h;
  (* keep *) logic [WR-1:0]  wfs_q_cc04h;
  (* keep *) logic [WWY-1:0] wfw_q_cc04h;
  logic [WAYS-1:0] wfo_q_cc04h;   // the way decoded (NGD-1: off the stale ways' path)
  (* keep *) logic [WR-1:0]  wms_q_cc04h;   // {wfs, wfw} again, for dcu_btag's RMW (DI-25)
  (* keep *) logic [WWY-1:0] wmw_q_cc04h;
  (* keep *) logic [WR+WWY-1:0] wfk_q_cc04h;   // {wfs, wfw} again, for the queue's stale marks
  logic [WF-1:0]       wff_q_cc04h;
  logic [WR-1:0]       ftws_cc02h;
  logic                wfc_q_cc04h;      // the fill's write changes its entry (below)
  logic [WWY-1:0]      ftwy_cc02h;
  logic [WF-1:0]       ftwf_cc02h;
  assign ftws_cc02h = gfa_q_cc04h ? wfs_q_cc04h : pes_q_cc02h[0];
  assign ftwy_cc02h = gfa_q_cc04h ? wfw_q_cc04h : pey_q_cc02h[0];
  assign ftwf_cc02h = gfa_q_cc04h ? wff_q_cc04h : pef_q_cc02h[0];
  always_comb begin
    for (int w = 0; w < WAYS; w++) begin
      fm_cc02h[w*WFE +: WFE] = {WFE{rst_r01h || ftwy_cc02h == WWY'(w)}};
      fv_cc02h[w*WFE +: WFE] = rst_r01h ? '0 : {1'b1, ftwf_cc02h};
    end
  end
  for (genvar r = 0; r < NSET; r++) begin : g_ft
    logic                ft_en_cc02h;
    logic [WAYS*WFE-1:0] ftn_cc02h;
    assign ft_en_cc02h = rst_r01h || ((pw_cc02h || (gfa_q_cc04h && wfc_q_cc04h)) &&
                                      ftws_cc02h == WR'(r));
    assign ftn_cc02h   = (ft_q_cc03h[r] & ~fm_cc02h) | (fv_cc02h & fm_cc02h);
    always_ff @(posedge dcu_core_clk) begin
      if (ft_en_cc02h) ft_q_cc03h[r] <= ftn_cc02h;
    end
  end

  // ---- D0: the lead's set, its payload and the fold compare ----------------
  // The predicted way is decided here, a cycle ahead of the access, from the
  // fold row and the payload's fold on the channel's wires, so that D1's
  // SRAM address and ce start from flops.
  logic lv_cc02h;
  assign lv_cc02h = |pk_q_cc02h;
  logic          plc_cc04h;            // a miss placed (a credit)
  logic [WR-1:0]  set_cc02h;
  logic [WI-1:0]  rids_cc02h;
  logic [WF-1:0]  folds_cc02h;
  logic           drops_cc02h;
  logic [WSL-1:0] slot_cc02h;
  always_comb begin
    set_cc02h   = '0;
    rids_cc02h  = '0;
    folds_cc02h = '0;
    drops_cc02h = 1'b0;
    slot_cc02h  = '0;
    for (int s = 0; s < SLOTS; s++)
      if (pks_q_cc02h[s]) set_cc02h = set_cc02h | lsi_cc02h[s*WS + NB +: WR];
    for (int s = 0; s < SLOTS; s++)
      if (pk_q_cc02h[s]) begin
        rids_cc02h  = rids_cc02h | rid_cc02h[s*WI +: WI];
        folds_cc02h = folds_cc02h | fold_cc02h[s*WF +: WF];
        drops_cc02h = drops_cc02h | drop_cc02h[s];
        slot_cc02h  = slot_cc02h | WSL'(s);
      end
  end
  // The row selects, predecoded from each slot's set on the wires (an AND
  // of two 8-wide selects after the pick, not a compare after it).
  logic [NSP-1:0] lsd_cc02h [SLOTS];
  logic [NSP-1:0] sps_cc02h, spt_cc02h;
  always_comb begin
    sps_cc02h = '0;
    spt_cc02h = '0;
    for (int s = 0; s < SLOTS; s++) begin
      lsd_cc02h[s] = pdec(lsi_cc02h[s*WS + NB +: WR]);
      sps_cc02h = sps_cc02h | (lsd_cc02h[s] & {NSP{pks_q_cc02h[s]}});
      spt_cc02h = spt_cc02h | (lsd_cc02h[s] & {NSP{pkt_q_cc02h[s]}});
    end
  end
  logic [WAYS*WFE-1:0] fr_cc03h;
  always_comb begin
    fr_cc03h = '0;
    for (int r = 0; r < NSET; r++) begin
      if (sps_cc02h[NRL + (r >> WRL)] && sps_cc02h[r & (NRL - 1)])
        fr_cc03h[WAYS/2*WFE-1:0] = fr_cc03h[WAYS/2*WFE-1:0] | ft_q_cc03h[r][WAYS/2*WFE-1:0];
      if (spt_cc02h[NRL + (r >> WRL)] && spt_cc02h[r & (NRL - 1)])
        fr_cc03h[WAYS*WFE-1:WAYS/2*WFE] = fr_cc03h[WAYS*WFE-1:WAYS/2*WFE] |
                                          ft_q_cc03h[r][WAYS*WFE-1:WAYS/2*WFE];
    end
  end
  logic [WQ-1:0] fei_cc04h;            // the D1 lookup's entry (the queue entries below)
  logic [WAYS-1:0] fm_cc03h;
  always_comb begin
    for (int w = 0; w < WAYS; w++)
      fm_cc03h[w] = fr_cc03h[w*WFE + WF] && fr_cc03h[w*WFE +: WF] == folds_cc02h;
  end
  logic am_cc03h;
  assign am_cc03h = |fm_cc03h;
  // The read-after-write margin (DI-42, MA's DCU tab rev 121): a lead whose
  // fold row the fill writes this cycle or wrote last cycle discards its fold
  // compare at D2 and takes the mispredict's re-read, which reads its tag's
  // way and never the fold table. Beside the compare, from bctl's flops.
  logic           ftfe_cc04h;           // the fill's fold write, this cycle (gfa && wfc,
  logic           ftfe_q_cc04h;         // its own flop: it opens every slot's pick)
  assign ftfe_cc04h = ftfe_q_cc04h;
  logic           ftp_q_cc04h;          // and last cycle's, with its row
  logic [WR-1:0]  ftps_q_cc04h;
  logic [NSP-1:0] ftpp_q_cc04h;         // its row, predecoded (the fills' snapshot)
  logic [NSP-1:0] wsp_q_cc04h;          // the write's row, predecoded (below)
  // The flags, one gate open in a write's cycle and the next (when they
  // clear); mgp, each fill slot's set is last cycle's write's (DI-43, below).
  logic [NFW-1:0] mgp_q_cc04h, mgpn_cc04h;
  // ftps/ftpp are read only under ftp_q, so they load at every open of the
  // gate (one group with the flags, CG-4): under ftp_q they hold the write's.
  logic ftp_en_cc04h;
  assign ftp_en_cc04h = rst_r01h || ftfe_cc04h || ftp_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (ftp_en_cc04h) begin
      ftp_q_cc04h  <= !rst_r01h && ftfe_cc04h;
      mgp_q_cc04h  <= mgpn_cc04h & {NFW{!rst_r01h}};
      ftps_q_cc04h <= wfs_q_cc04h;
      ftpp_q_cc04h <= wsp_q_cc04h;
    end
  end
  logic           mg_cc04h;
  assign mg_cc04h = lv_cc02h && ((ftfe_cc04h && wfs_q_cc04h == set_cc02h) ||
                                 (ftp_q_cc04h && ftps_q_cc04h == set_cc02h));
  logic           mgq_q_cc04h;          // a cycle on (D1)
  always_ff @(posedge dcu_core_clk) begin
    mgq_q_cc04h <= mg_cc04h;
  end

  // The lead a cycle on: its slot (every cycle: 0 is none), and under it its
  // set, payload and predicted way. The flops the SRAM's address and ce read
  // are copied (keep): those outputs' budgets hold every path they start
  // (NGD-7), and the arbitration reads the other copies.
  logic [SLOTS-1:0]    pk_q_cc03h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) pk_q_cc03h <= '0;
    else          pk_q_cc03h <= pk_q_cc02h;
  end
  logic ld_en_cc02h;
  assign ld_en_cc02h = lv_cc02h;
  (* keep *) logic [WR-1:0] set_q_cc03h;
  (* keep *) logic [WR-1:0] seto_q_cc03h;   // set's copy for sa (NGD-7)
  (* keep *) logic [WR-1:0] setw_q_cc03h;   // its copy for the no-park window (NGD-7: sa)
  logic [WI-1:0]   rid_q_cc03h;
  logic [WSL-1:0]  slot_q_cc03h;
  (* keep *) logic drop_q_cc03h;
  logic [WAYS-1:0] fm_q_cc04h;
  (* keep *) logic am_q_cc04h;
  (* keep *) logic            dropo_q_cc03h;
  (* keep *) logic [WAYS-1:0] fmo_q_cc04h;
  (* keep *) logic            amo_q_cc04h;
  (* keep *) logic            dropx_q_cc03h, amx_q_cc04h;   // exm's copies (rdx)
  (* keep *) logic            dropm_q_cc03h;   // mc's copy (NGD-7)
  always_ff @(posedge dcu_core_clk) begin
    if (ld_en_cc02h) begin
      set_q_cc03h   <= set_cc02h;
      seto_q_cc03h  <= set_cc02h;
      setw_q_cc03h  <= set_cc02h;
      rid_q_cc03h   <= rids_cc02h;
      slot_q_cc03h  <= slot_cc02h;
      drop_q_cc03h  <= drops_cc02h;
      fm_q_cc04h    <= fm_cc03h;
      am_q_cc04h    <= am_cc03h;
      dropo_q_cc03h <= drops_cc02h;
      fmo_q_cc04h   <= fm_cc03h;
      amo_q_cc04h   <= am_cc03h;
      dropx_q_cc03h <= drops_cc02h;
      dropm_q_cc03h <= drops_cc02h;
      amx_q_cc04h   <= am_cc03h;
    end
  end

  // ---- D1 ---------------------------------------------------------------------
  logic v_cc03h;
  assign v_cc03h = |pk_q_cc03h;
  function automatic logic [NFW-1:0] lowest_f(input logic [NFW-1:0] m);
    for (int f = 0; f < NFW; f++) begin
      lowest_f[f] = m[f];
      for (int j = 0; j < f; j++) lowest_f[f] = lowest_f[f] && !m[j];
    end
  endfunction
  // The predicted way: the lowest whose fold matches (CCV_DCU_WAYPRED_SEL 0).
  function automatic logic [WAYS-1:0] lowest(input logic [WAYS-1:0] m);
    for (int w = 0; w < WAYS; w++) begin
      lowest[w] = m[w];
      for (int j = 0; j < w; j++) lowest[w] = lowest[w] && !m[j];
    end
  endfunction
  // The predicted way: the lowest matching way's index, a priority encoder.
  logic [WWY-1:0] pw_cc04h;
  always_comb begin
    pw_cc04h = '0;
    for (int w = WAYS - 1; w >= 0; w--) if (fmo_q_cc04h[w]) pw_cc04h = WWY'(w);
  end

  // The lookup a cycle on (D2): its req_id, slot, set and predicted way.
  logic lc_en_cc03h;
  assign lc_en_cc03h = v_cc03h;
  logic [WI-1:0]   rid_q_cc04h;
  (* keep *) logic [WSL-1:0] slot_q_cc04h;
  logic [WR-1:0]   set_q_cc04h;
  // Part 3's stores (DI-189): the D1 lookup is a store (its kind lands with
  // the payload): it keeps a granted lead's access, a read nobody uses, and
  // waits as a loser; the D2 lookup's, the loser's to be written, each
  // hit-FIFO entry's; the waiter's.
  logic            st_cc03h;
  logic            kd2_q_cc04h, kp_q_cc04h, kw_cc04h;
  logic [QD-1:0]   kq_q_cc04h;
  logic [QD-1:0]   qin_cc04h;          // in the hit FIFO (below)
  // The waiter's grant was a store read's (internal, and the output's copy),
  // and its {set, way} and store-data entry a cycle on (G + 1).
  (* keep *) logic gwk_q_cc04h;
  (* keep *) logic gwko_q_cc04h;   // gwk's copy for sg (NGD-7)
  logic            sgv_q_cc04h;
  (* keep *) logic [WR+WWY-1:0] sga_q_cc04h;
  (* keep *) logic [WR+WWY-1:0] sgao_q_cc04h;   // sga's copy for the output (NGD-7)
  logic            sg2v_q_cc04h;                 // the store read at G + 2, and its set
  logic [GAP-5:0]  sgd_q_cc04h;                  // sg2v a cycle on, ...: [GAP-5] is dcu_bord's bh
  logic [WR-1:0]   sg2s_q_cc04h;
  logic [1:0]      bklq_q_cc04h;                 // dcu_bord's bookings, flopped (DI-190 (C))
  logic [2*WR-1:0] bksq_q_cc04h;
  logic            bkq_q_cc04h;                  // bk, from bk0 and bk1 by this cycle's store read
  logic [WST-1:0]  sgi_q_cc04h;
  logic [WST-1:0]  esti_q_cc04h [QD];
  // The store ack's lane.
  logic            sal_q_cc04h, sav_q_cc04h;
  // The ack lane's ports, copies of sal_q and sav_q (which the gate below
  // reads): each port straight from a flop of its own (MA rev 536 on
  // DI-201, the arrival-0 condition of rev 456).
  (* keep *) logic sal_p_q_cc04h;
  (* keep *) logic sav_p_q_cc04h;
  logic [WI-1:0]   srid_q_cc04h;
  logic [WSL-1:0]  sslot_q_cc04h;
  logic [WAYS-1:0] pw2_q_cc04h;
  logic            am2_q_cc04h;
  logic            mg2_q_cc04h;          // its fold row was read in the margin
  logic            ksn_q_cc04h;          // its set is the write's at D2
  logic [WAYS-1:0] s1k_q_cc04h, s2k_q_cc04h;  // kwa's way, if its set is kwa's at D2 and the write one, two back
  logic [WAYS-1:0] s3k_q_cc04h;           // and three back (the tag written at W+1, DI-72)
  logic [WQ-1:0]   ei_q_cc04h;
  (* keep *) logic [WSL-1:0] mslot_q_cc04h;   // drives the output only
  // Declared here, ahead of their first use (CCV-L30, IN-11); each is
  // described where it is written.
  (* keep *) logic [WSL-1:0] aoslot_q_cc04h;
  logic              kw1_q_cc04h, kw2_q_cc04h;   // a fill wrote at W one, two cycles back
  logic [WR+WWY-1:0] kwa_q_cc04h;         // its {set, way} (W's are two cycles apart)
  logic [WAYS-1:0]   npl_cc04h;
  logic [WAYS-1:0] npq_q_cc04h;         // npd2 at the lookup's D1
  logic [NSP-1:0]  npd_q_cc04h;         // the lookup's set at D2, predecoded (nsd)
  logic            nsd_cc04h;           // that set in the window at D2 (a loser's)
  logic hn_q_cc04h;   // the waiter changed and is not yet written
  logic sh_q_cc04h;   // the store-read hold, a cycle early (MA rev 578 (3))
  logic shn_cc04h;
  logic [WR-1:0] shs_cc04h;
  logic [WR-1:0] oset_q_cc04h, aset_q_cc04h;   // the late answer's set at G+1 and from av
  logic lb_cc04h, wnd_cc04h, ga_en_cc04h;
  logic x4h_cc04h, x4m_cc04h;
  logic [WL-1:0]   epa_q_cc04h  [QD];
  logic push_m_cc04h, pop_m_cc04h;
  logic [WQ-1:0] pix_cc04h;           // the pushed entry: D3's, or a relook's miss (never both)
  logic [WQ:0] mnn_cc04h;
  logic            fu_q_cc04h;         // the victim's PLRU touch, a cycle on
  logic [WR-1:0]   fus_q_cc04h;
  logic [WWY-1:0]  fuw_q_cc04h;
  logic            wf_en_cc04h;        // the next write's fields captured (below)
  logic [NFW-1:0]  vs2_q_cc04h;         // the slot checked last cycle, its snapshot now
  logic            pa_cc04h, nm_cc04h, tk_cc04h;
  logic [WAYS-1:0] exn_cc04h;           // the payload's, as rsn
  logic [WAYS-1:0] exc_cc04h [NFW];     // each slot's, as rsc
  logic hf_cc04h, af_cc04h, hf0_cc04h, af0_cc04h;
  logic hgw_cc04h, afw_cc04h, hge_cc04h, afe_cc04h;   // (by the victim: DI-256)
  logic [NFW-1:0] gf_cc04h, svn_cc04h;
  logic wfg_en_cc04h;
  logic           chg_cc04h;
  logic [WR-1:0]   hse_cc04h;
  logic [WR+WWY-1:0] arow_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (lc_en_cc03h) begin
      rid_q_cc04h  <= rid_q_cc03h;
      slot_q_cc04h <= slot_q_cc03h;
      ei_q_cc04h   <= fei_cc04h;
      mslot_q_cc04h <= slot_q_cc03h;
      aoslot_q_cc04h <= slot_q_cc03h;
      set_q_cc04h  <= set_q_cc03h;
      kd2_q_cc04h  <= st_cc03h;
      npq_q_cc04h  <= npl_cc04h;
      npd_q_cc04h  <= pdec(setw_q_cc03h);
      pw2_q_cc04h  <= lowest(fm_q_cc04h);
      am2_q_cc04h  <= am_q_cc04h;
      mg2_q_cc04h  <= mgq_q_cc04h;
      // Its set against a fill write's, a cycle ahead (DI-70): the address
      // kwa holds at its D2 (a write one or two cycles back), and the next
      // write's (one at its D2).
      // (kwa at D2 is this {wfs, wfw}, and kw1 and kw2 then gfs and kw1:
      // the way decoded a cycle ahead)
      s1k_q_cc04h  <= wfo_q_cc04h & {WAYS{set_q_cc03h == wfs_q_cc04h && gfs_q_cc04h}};
      s2k_q_cc04h  <= wfo_q_cc04h & {WAYS{set_q_cc03h == wfs_q_cc04h && kw1_q_cc04h}};
      s3k_q_cc04h  <= (WAYS'(1) << kwa_q_cc04h[WWY-1:0]) &
                      {WAYS{!NARROW && set_q_cc03h == kwa_q_cc04h[WWY +: WR] && kw2_q_cc04h}};
      ksn_q_cc04h  <= wf_en_cc04h ? set_q_cc03h == hse_cc04h : set_q_cc03h == wfs_q_cc04h;   // (wfs next cycle;
                                         // compared before the select, which wfs's own enable is)
    end
  end

  // ---- the bank's state (stage 04) ------------------------------------------
  // This cycle's access: whose it is (one-hot, or none) and, for all but a
  // new lookup's, its {set, way}; its answer's req_id and slot.
  (* keep *) logic gn_q_cc04h;     // the new lookup (D1 this cycle)
  logic lbk_q_cc04h;               // its order compare, flopped (DI-190 (A)): held, it answers nothing
  logic hl_q_cc04h;                // a held lead at D2 (bctl_store_no_answer's twin term)
  // The grants' copies for the SRAM's address and ce (keep; NGD-7).
  (* keep *) logic gno_q_cc04h, gqo_q_cc04h, gro_q_cc04h, gxo_q_cc04h;
  // dcu_fix's request: its lead flopped, then its payload captured and held
  // pending until granted.
  logic            fxv_q_cc04h, fp_q_cc04h, fw_q_cc04h;
  (* keep *) logic [WR+WWY-1:0] fa_q_cc04h;   // (the cancel's compare)
  (* keep *) logic [WR+WWY-1:0] fao_q_cc04h;  // fa's copy for sa (NGD-7)
  // ga, ra and gq's copies for the pick's exclusion (exm; NGD-7: sa, mc)
  (* keep *) logic gqx_q_cc04h;
  // (the exclusion's copies of ga/ra, predecoded: set and way one-hot; NGD)
  (* keep *) logic [NSP-1:0]  gaxd_q_cc04h, raxd_q_cc04h;
  (* keep *) logic [WAYS-1:0] gaxo_q_cc04h, raxo_q_cc04h;
  (* keep *) logic gq_q_cc04h;     // a waiter (the queue's head, or the bypass)
  (* keep *) logic gr_q_cc04h;     // the mispredict re-read
  (* keep *) logic gb_q_cc04h;     // the booked write (DI-188)
  (* keep *) logic gbo_q_cc04h, gbi_q_cc04h;   // its copies for sa and wdata (NGD-7)
  logic            mph_q_cc04h;    // a re-read held by a booking (DI-240)
  // The park re-read (MA rev 576-579): its want a cycle on (pkq, the
  // capture's enable: own flop, CG-5), its grant (gp, at the access; gpo,
  // sa's copy), the request captured at G + 1 (prs, prw, kid, kslot: the
  // go's slot is valid then), and bkw's flop (the next cycle's booked
  // write, from the booking chain: an output from a flop of its own).
  logic            pkq_q_cc04h;
  (* keep *) logic gp_q_cc04h, gpo_q_cc04h, gpm_q_cc04h;   // (gpm: mc's copy)
  logic [WR-1:0]   prs_q_cc04h;
  logic [WWY-1:0]  prw_q_cc04h;
  logic [WI-1:0]   kid_q_cc04h;
  logic [WSL-1:0]  kslot_q_cc04h;
  (* keep *) logic bkw_q_cc04h;
  logic            op_q_cc04h;      // the answer carry's: the access was the park's
  (* keep *) logic pavq_q_cc04h;    // av for dcu_park: every answer but the park's own
  // The booking's {set, way}, taken here from dcu_bord's held bwa a cycle
  // after its bh (bhq, at W-1), so the access at W reads it from flops: sa
  // and the macros' address see no input (NGD-5, NGD-8); bao is sa's copy.
  logic                         bhq_q_cc04h;
  (* keep *) logic [WR+WWY-1:0] ba_q_cc04h;
  (* keep *) logic [WR+WWY-1:0] bao_q_cc04h;
  (* keep *) logic gx_q_cc04h;     // dcu_fix's
  // ce's own: the new lookup's grant, and any other access's (keep; NGD-7).
  (* keep *) logic gnc_q_cc04h, ceo_q_cc04h, gxg_q_cc04h;
  // The fill's write: the SRAM's address, we and the buffer's valid (keep).
  (* keep *) logic gfo_q_cc04h, weo_q_cc04h, gfd_q_cc04h;
  // The data SRAMs' own copies (NGD-7): we, the fill's and dcu_fix's grants.
  (* keep *) logic wei_q_cc04h, gfi_q_cc04h, gxi_q_cc04h;
  (* keep *) logic gncx_q_cc04h, cex_q_cc04h, wex_q_cc04h;   // exm's copies (rdx)
  // The queue's head is CCV_DCU_BANK_AGE old (from flops, a cycle ahead).
  logic            aged_q_cc04h;
  (* keep *) logic [WR+WWY-1:0] ga_q_cc04h, ra_q_cc04h;   // (kept apart from gax, rax)
  (* keep *) logic [WR+WWY-1:0] gao_q_cc04h;              // ga's copy for sa (NGD-7)
  (* keep *) logic [WR-1:0]     gas_q_cc04h;              // ga's set's copy for sck (NGD-7)
  logic gl_q_cc04h;                                       // ga loaded last cycle: spin is the old set's
  logic [WI-1:0]   grid_q_cc04h, rrid_q_cc04h;
  logic [WSL-1:0]  gslot_q_cc04h, rslot_q_cc04h;
  // The lookup at D2: granted and not dropped (wn), or a loser not dropped (lq).
  // wn is kept: aown_q_cc04h is its copy for the port (NGD-7), the same next
  // value, which synthesis would otherwise merge back into one flop.
  (* keep *) logic wn_q_cc04h;
  logic            lq_q_cc04h;
  (* keep *) logic puo_q_cc04h;           // wn or lq, the copy for dcu_btag's pu (DI-232)
  // A loser that hit, waiting to be written into the queue (pq), and its entry.
  logic            pq_q_cc04h;
  logic [WI-1:0]   prid_q_cc04h;
  logic [WSL-1:0]  pslot_q_cc04h;
  logic [WR+WWY-1:0] pa_q_cc04h;
  logic [WTS-1:0]  pts_q_cc04h;
  // The queue: a FIFO of hits.
  logic [WI-1:0]   qrid_q_cc04h  [QD];
  logic [WSL-1:0]  qslot_q_cc04h [QD];
  logic [WR+WWY-1:0] qa_q_cc04h  [QD];
  logic [WTS-1:0]  qts_q_cc04h   [QD];
  (* keep *) logic [WQ-1:0] qh_q_cc04h;   // (qhs_q is its copy)
  (* keep *) logic [WQ-1:0] qha_q_cc04h;  // the same, for the age compare
  (* keep *) logic [WQ-1:0] qhk_q_cc04h;  // the same, for the head's kind (kw; NGD-1)
  (* keep *) logic [WTS-1:0] tsa_q_cc04h;  // copies of ts's low bits, for the age compares
  (* keep *) logic [WTS-1:0] tsb_q_cc04h;
  logic [WQ-1:0]   qt_q_cc04h;
  logic [WQ:0]     qn_q_cc04h;
  logic [WRS-1:0]  ts_q_cc04h;      // the time: its low WTS bits the ages', all of it the retry's stamp
  // The answer carry (a cycle after the access; av a cycle on) and misses.
  logic            oq_q_cc04h;
  logic [WI-1:0]   orid_q_cc04h;
  logic [WSL-1:0]  oslot_q_cc04h;
  logic            aage_q_cc04h;
  (* keep *) logic av_q_cc04h, alate_q_cc04h;     // {av, alate} for the outputs only (NGD-7)
  (* keep *) logic avz_q_cc04h, alatez_q_cc04h;   // {av, alate}'s copies for the logic inside (NGD-7)
  logic            gta_q_cc04h;     // the waiter's grant was the aged head's (ta)
  // The waiter's deadline beside its fields, and the answer's age a cycle
  // after its access (DI-149).
  logic [WTS-1:0]  gdl_q_cc04h;
  logic            oage_q_cc04h;
  // The answer's leads (DI-149): each a copy of the next value of a flop
  // the answer reads, so each drives its port straight.
  (* keep *) logic avl_q_cc04h, aown_q_cc04h;
  logic [WI-1:0]   arid_q_cc04h;
  logic [WSL-1:0]  aslot_q_cc04h;
  // Entry credits: one a cycle, the rest owed.
  logic [WQ+1:0]   ow_q_cc04h;
  logic            er_q_cc04h;
  // A hit's PLRU update, a cycle on (CG-5: its enable from flops).
  logic            pu_q_cc04h;
  logic [WR-1:0]   pus_q_cc04h;
  logic [WWY-1:0]  puw_q_cc04h;

  // ---- tag-stale marking's state (increment B, DI-70) ------------------------
  logic [QD-1:0]     qs_q_cc04h;          // a hit-FIFO entry is stale
  logic              hs_q_cc04h;          // the queue's head is (qne && qs[qh])
  logic              hnw_q_cc04h;          // the queue's head is held, in the no-park window (DI-158)
  logic [WQ-1:0]     qe_q_cc04h [QD];     // its queue entry (its line)
  logic [WQ-1:0]     pe_q_cc04h;          // the loser written next: its entry
  logic              ps_q_cc04h;          // and stale
  logic [WQ-1:0]     gae_q_cc04h;         // the next waiter's entry (freed at its access)
  (* keep *) logic   xv_q_cc04h;          // the relook asks (kept apart from its output copy)
  (* keep *) logic   xvo_q_cc04h;         // a copy for the output (NGD-7: xv_q also reaches tpf)
  logic              x1_q_cc04h, x2_q_cc04h, x3_q_cc04h, x4_q_cc04h;   // taken, a cycle on ...
  logic [WQ:0]       mn_q_cc04h;          // the miss-wait FIFO's count (below)
  logic              ph_q_cc04h;          // dcu_pf_bq's head shown, a cycle back (DI-232)
  logic              xk_q_cc04h;          // the ask is a prefetch check's
  logic              pp_q_cc04h;          // its pop
  logic              k1_q_cc04h, k2_q_cc04h, k3_q_cc04h;   // the check taken, a cycle on ...
  (* keep *) logic   kl_q_cc04h;          // a copy of k2 for dcu_mshr (NGD-7)
  (* keep *) logic [WL-1:0]     kpa_q_cc04h;         // a copy of xl for dcu_mshr (NGD-7)
  (* keep *) logic [WL-1:0] kpc_q_cc04h;  // the same, for the writeback-buffer compare (khd)
  (* keep *) logic [WR-1:0] xs_q_cc04h;   // the output's
  (* keep *) logic [WR-1:0] xsi_q_cc04h;  // the same, for the rest
  (* keep *) logic [WL-1:0]     xl_q_cc04h;
  logic [WQ-1:0]     xe_q_cc04h;
  logic              xh_q_cc04h, xst_q_cc04h;
  logic [WAYS-1:0]   xk3_q_cc04h;
  logic [WWY-1:0]    xw_q_cc04h;
  // The no-park window (DI-158, below): the ways of the D2 lookup's set no
  // read may answer from; the head candidates' (qh, qh + 1, qh + 2) and the
  // relook's new way, inside it.
  logic              np0_cc04h, np1_cc04h, np2_cc04h, npx_cc04h;

  // ---- the D side: this cycle's events and the next access's owner (04) ----
  // This cycle's access is real: a new lookup's unless dropped or unmatched.
  logic acc_cc04h;
  assign acc_cc04h = (gn_q_cc04h && !drop_q_cc03h && am_q_cc04h) || gq_q_cc04h ||
                    gr_q_cc04h || gx_q_cc04h || gfa_q_cc04h || gb_q_cc04h || gp_q_cc04h || gev_q_cc04h;
  // D2: the mispredict, the misses and the loser that hit.
  logic [WWY-1:0] hw_cc04h;
  assign hw_cc04h = enc(way_cc04h);
  logic mpr_cc04h;
  assign mpr_cc04h = wn_q_cc04h && hit_cc04h &&   // both one-hot on a hit
                     (mg2_q_cc04h || ~|(way_cc04h & pw2_q_cc04h));   // or its row in the margin (DI-42)
  // Tag-stale at D2 (DI-70): the hit names the {set, way} of a fill's write
  // at W after its tag read (its D0, two cycles back) and before its data
  // read. dcu_btag writes the tag at W+1 (DI-72), so a D0 at W+1 reads the
  // old tag too: W at D0 - 1 or D0 for a granted lookup (read at D1); also
  // D1 or now for a loser or a re-read (read after D2).
  // The ways each case would make stale, from flops alone, so the hit's way
  // (an input) meets them in one AND-OR.
  logic [WAYS-1:0] sk1_cc04h, sk2_cc04h;
  assign sk2_cc04h = s2k_q_cc04h | s3k_q_cc04h;                       // any lookup
  assign sk1_cc04h = s1k_q_cc04h |                                    // a loser or re-read
                     (wfo_q_cc04h & {WAYS{gfs_q_cc04h && ksn_q_cc04h}});
  // mst: stale were it read after D2 (a loser, a re-read); m2st: stale for
  // a granted lookup too. A re-read is a granted hit, so it is stale on mst.
  logic mst_cc04h, m2st_cc04h, dst_cc04h;
  // A hit inside the no-park window (DI-158) is stale too, for every kind:
  // it never answers from this read, and relooks.
  // npq_q folded into the stale ways, so the hit's way meets one AND-OR.
  assign mst_cc04h  = |(way_cc04h & ((sk1_cc04h | sk2_cc04h) & {WAYS{!NOSTALE}} | npq_q_cc04h));
  assign m2st_cc04h = |(way_cc04h & (sk2_cc04h & {WAYS{!NOSTALE}} | npq_q_cc04h));
  // A loser whose set is in the window at its D2 (nsd: a check, the
  // snapshot or the payload in that cycle) is stale too: queued, it could
  // go at D2 + 1 and read at the pick (D2 + 2), past the reads the pick
  // keeps out (exm); a granted lookup's read is in flight at the snapshot.
  assign dst_cc04h = hit_cc04h && (lq_q_cc04h ? mst_cc04h || nsd_cc04h : m2st_cc04h || (mpr_cc04h && mst_cc04h));
  logic mp_cc04h;                     // the re-read: not for a stale lookup, which waits
  assign mp_cc04h = mpr_cc04h && !mst_cc04h;
  logic wst_cc04h;                    // a granted lookup gone stale: it waits as a loser
  assign wst_cc04h = wn_q_cc04h && dst_cc04h;
  logic lh_cc04h;                     // the loser that hit, the bypass's
  assign lh_cc04h = lq_q_cc04h && hit_cc04h && !mst_cc04h && !nsd_cc04h;
  logic lhs_cc04h;                    // a stale lookup to the hit FIFO
  assign lhs_cc04h = (lq_q_cc04h && hit_cc04h && dst_cc04h) || wst_cc04h;
  // The head is stale (it waits for its relook); the loser written next is.
  logic hsk_cc04h;                   // from its flop, a cycle ahead (below)
  assign hsk_cc04h = hs_q_cc04h;
  // The waiter: the queue's head; else the loser written next; else the
  // loser at D2 that hit (the bypass), youngest last.
  // The queue's not-empty and more-than-one, flopped beside qn_q (NGD-1:
  // a compare on qn_q fanned out to every waiter decision).
  logic qne_cc04h, qne_q_cc04h, qn1_q_cc04h;
  assign qne_cc04h = qne_q_cc04h;
  logic wv_cc04h;
  // A store waiter goes only when dcu_bord can book its write (bk).
  assign kw_cc04h = qne_cc04h ? kq_q_cc04h[qhk_q_cc04h] : pq_q_cc04h ? kp_q_cc04h : lq_q_cc04h && kd2_q_cc04h;
  // Nor while dcu_park holds an old entry (MA rev 569 (4c)).
  // Nor while a late answer of this bank (a load waiter or a re-read, older
  // than any waiter granted now) is between its access and its rarb decision
  // (MA rev 575): its parked answer would re-read a line the store wrote. The
  // window is address-free, from flops only: a superset of the same line.
  // The window's set is compared a cycle early (MA rev 578 (3), the model's
  // CCV_DCU_STORE_HOLD=3): sh_q holds when the {set, way} the next grant
  // reads (ga, as written this cycle) shares its set with a late answer
  // that will be in the window then. A head being written (wnd) holds a
  // cycle: its set is compared the next. Nor while dcu_park pins its line
  // (spin, MA rev 578 (4): the answer to last cycle's sck, ga's set, at
  // ga's way), nor the cycle after ga loads (gl: that answer is the old
  // set's).
  logic sp_cc04h;
  assign sp_cc04h = gl_q_cc04h || spin_cc04h[ga_q_cc04h[WWY-1:0]];
  logic hz_cc04h;
  assign hz_cc04h = sh_q_cc04h || wnd_cc04h;
  logic kb_cc04h;                     // the waiter may go as far as the store's book goes
  assign kb_cc04h = !kw_cc04h || ((SNB || bkq_q_cc04h) && (POS || !(pold_cc04h || pkw_cc04h)) && (SNH || !hz_cc04h) && (SPI || !sp_cc04h));
  assign wv_cc04h = (qne_cc04h ? !hsk_cc04h && !hnw_q_cc04h : pq_q_cc04h ? !ps_q_cc04h : lh_cc04h) &&
                    kb_cc04h;
  logic wvf_cc04h;                    // the same from flops (the fill's fields' enable)
  assign wvf_cc04h = qne_cc04h ? !hsk_cc04h && !hnw_q_cc04h : pq_q_cc04h && !ps_q_cc04h;
  logic [WI-1:0]     wrid_cc04h;
  logic [WSL-1:0]    wslot_cc04h;
  logic [WR+WWY-1:0] wa_cc04h;
  logic [WTS-1:0]    wdl_cc04h;         // its deadline (as the queue holds it)
  always_comb begin
    if (qne_cc04h) begin
      wdl_cc04h   = qts_q_cc04h[qh_q_cc04h];
      wrid_cc04h  = qrid_q_cc04h[qh_q_cc04h];
      wslot_cc04h = qslot_q_cc04h[qh_q_cc04h];
      wa_cc04h    = qa_q_cc04h[qh_q_cc04h];
    end else if (pq_q_cc04h) begin
      wdl_cc04h   = pts_q_cc04h;
      wrid_cc04h  = prid_q_cc04h;
      wslot_cc04h = pslot_q_cc04h;
      wa_cc04h    = pa_q_cc04h;
    end else begin
      wdl_cc04h   = ts_q_cc04h[WTS-1:0] + WTS'(AGE - 3);
      wrid_cc04h  = rid_q_cc04h;
      wslot_cc04h = slot_q_cc04h;
      wa_cc04h    = {set_q_cc04h, hw_cc04h};
    end
  end
  // A waiter ages from its D1: the head is aged at the arbitration when
  // CCV_DCU_BANK_AGE has passed by its access (the model's now - born >= age),
  // its stamp taken at its D2. Next cycle's head is this one's, or the one
  // behind it after a pop; a head written into an empty queue is too young.
  // Each entry's age is compared in parallel, the head's then selected.
  // Each entry's stamp is compared in parallel, from two copies of the
  // time's low bits (eight entries each: one copy would load each bit ~40x),
  // and the head's flag then selected by its own copies of the head.
  logic [QD-1:0] eag_cc04h;
  logic [WTS-1:0] dt_cc04h [QD];
  always_comb begin
    for (int e = 0; e < QD; e++) begin
      dt_cc04h[e]  = ((e < QD / 2) ? tsa_q_cc04h : tsb_q_cc04h) - qts_q_cc04h[e];
      eag_cc04h[e] = !dt_cc04h[e][WTS-1];
    end
  end
  // Each entry's flag is sticky once its deadline passes, until the entry
  // is written again (DI-158): the stamp is WTS bits, so an entry starved
  // 2^(WTS-1) cycles past its deadline (behind heads held in the no-park
  // window, under flood) would read young again when it becomes the head.
  // It is sampled from eag every 2^(WTS-2) cycles (qtk, from the time's
  // flops), within the 2^(WTS-1) an aged entry reads aged, and taken in
  // one gate of the queue's, so the enable is from flops.
  logic [QD-1:0] qag_q_cc04h, qw_cc04h;
  logic qtk_cc04h;                     // the sample tick
  assign qtk_cc04h = tsa_q_cc04h[WTS-3:0] == '0;
  // (one gate for the flags: a write clears its entry's, when set; a tick
  // while the queue holds an entry samples every entry's)
  logic qag_en_cc04h;
  assign qag_en_cc04h = rst_r01h || (pq_q_cc04h && |qag_q_cc04h) || (qtk_cc04h && qne_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (qag_en_cc04h)
      for (int e = 0; e < QD; e++)
        qag_q_cc04h[e] <= !rst_r01h && !qw_cc04h[e] && (qag_q_cc04h[e] || (qtk_cc04h && eag_cc04h[e]));
  end
  logic [QD-1:0] eaq_cc04h;            // aged, sticky
  assign eaq_cc04h = eag_cc04h | qag_q_cc04h;
  logic ag0_cc04h, ag1_cc04h;          // ts at or past the deadline
  // The age is WTS bits, so a head starved 2^(WTS-1) cycles past its
  // deadline (held fills under the park's cap, the queue full) would read
  // young again: aged_q stays set until the head leaves.
  assign ag0_cc04h = qne_cc04h && eaq_cc04h[qha_q_cc04h];
  assign ag1_cc04h = qn1_q_cc04h && eaq_cc04h[qha_q_cc04h + WQ'(1)];
  logic aged_cc04h;                   // a stale or held head is no waiter, aged or not
  assign aged_cc04h = aged_q_cc04h && !hsk_cc04h && !hnw_q_cc04h;
  // The park's cap (MA rev 461 (2)) stops the reads that could park: the
  // aged head, the new lookup (a loser then, which waits in the queue) and
  // the waiter. The mispredict's re-read, dcu_fix's access and the fills go
  // regardless, an unheld fill's write as if no read wanted the bank.
  logic agc_cc04h, lvc_cc04h, wvc_cc04h;
  assign agc_cc04h = aged_cc04h && (NCAP || !pcap_cc04h) && kb_cc04h;
  // The lead's same-set order (DI-189 (1), MA rev 446's set compare): its
  // kind lands only at D1, so every lead waits behind an older store-like
  // lookup of its set: in the hit FIFO, the loser to be written, at D2, at
  // D1 (its kind on the wires), the store read at G and G + 1, and dcu_bord's
  // live bookings (G + 2 to W).
  logic [QD-1:0] lkq_cc04h;
  always_comb begin
    for (int e = 0; e < QD; e++)
      lkq_cc04h[e] = !LBYP && qin_cc04h[e] && kq_q_cc04h[e] && qa_q_cc04h[e][WWY +: WR] == set_cc02h;
  end
  logic lblk_cc04h;
  assign lblk_cc04h = |lkq_cc04h ||
                      (pq_q_cc04h && kp_q_cc04h && pa_q_cc04h[WWY +: WR] == set_cc02h) ||
                      (lq_q_cc04h && kd2_q_cc04h && set_q_cc04h == set_cc02h) ||
                      (st_cc03h && set_q_cc03h == set_cc02h) ||
                      (gq_q_cc04h && gwk_q_cc04h && ga_q_cc04h[WWY +: WR] == set_cc02h) ||
                      (sgv_q_cc04h && sga_q_cc04h[WWY +: WR] == set_cc02h) ||
                      (!NOG2 && sg2v_q_cc04h && sg2s_q_cc04h == set_cc02h) ||
                      (bklq_q_cc04h[0] && bksq_q_cc04h[0 +: WR] == set_cc02h) ||
                      (bklq_q_cc04h[1] && bksq_q_cc04h[WR +: WR] == set_cc02h);
  // DI-190 (A), MA rev 516: the compare is flopped (lbk), never in this
  // cycle's decision; a held lead takes its access and is cancelled at D1.
  assign lvc_cc04h = lv_cc02h && (NCAP || !pcap_cc04h);
  assign wvc_cc04h = wv_cc04h && (NCAP || !pcap_cc04h);
  // The arbitration: the next cycle's access, if this one's is not real.
  // bf, from flops, is the enables' (CG-5): a superset of the grants' bfg,
  // which keeps the booking's cycles (bh, bw: inputs) for the booked write.
  logic bf_cc04h;
  assign bf_cc04h = !acc_cc04h;
  // The park re-read (MA rev 576-579): at G, its want with no go last cycle
  // and no held fill keeps the next access free (pwh; a held fill goes, and
  // rarb withholds the go on fhq); at G + 1 the go takes the next access
  // (tp). Neither is a waiter's: the re-read waits behind both (mph), the
  // booked write's bw goes regardless (rarb withholds the go on bkw).
  logic pwh_cc04h, tp_cc04h;
  logic fhi_cc04h;   // a fill held past its hold (below: fhq's term)
`ifdef CCV_CTL_BCTL_PARK_UNHELD
  assign pwh_cc04h = 1'b0;   // the control: the want keeps nothing free (park-unheld)
`else
  assign pwh_cc04h = pkw_cc04h && !pkg_cc04h && !fhi_cc04h;
`endif
  assign tp_cc04h  = pkg_cc04h;
  // The booking chain with the store read's G + 1 below it: bkw's next value.
  logic [GAP-3:0] bke_cc04h;
  assign bke_cc04h = {sgd_q_cc04h, sg2v_q_cc04h, sgv_q_cc04h};
  logic bfg_cc04h;
`ifdef CCV_CTL_BCTL_REREAD_BOOK
  logic bfr_cc04h;   // the control: the re-read ignores the booking
  assign bfr_cc04h = bf_cc04h && !pwh_cc04h && !pkg_cc04h;
`else
  logic bfr_cc04h;
  assign bfr_cc04h = bf_cc04h && !bh_cc04h && !bw_cc04h && !pwh_cc04h && !pkg_cc04h;
`endif
  assign bfg_cc04h = bf_cc04h && !bh_cc04h && !bw_cc04h && !pwh_cc04h && !pkg_cc04h;
  // The re-read: this cycle's mispredict, or one a booking held (mph); mpa
  // keeps every other grant out while either waits.
  logic mpa_cc04h;
  assign mpa_cc04h = mp_cc04h || mph_q_cc04h;
  // A held fill goes ahead of the re-read (MA rev 565: booked write, held
  // fill, re-read, aged waiter; the response's 32-cycle bound has no
  // re-read term): the re-read waits in mph behind it (thg, below).
  logic thg_cc04h;
  logic tr_cc04h;
`ifdef CCV_CTL_BCTL_REREAD_HELD
  assign tr_cc04h = bfr_cc04h && mpa_cc04h;   // the control: the re-read ignores the held fill
`else
  assign tr_cc04h = bfr_cc04h && mpa_cc04h && !thg_cc04h;
`endif
  logic tb_cc04h;   // the booked write's grant (bw: the access at W is free)
  assign tb_cc04h = bw_cc04h;
  logic tbw_cc04h;  // and its ce and we, unless the merge read's UE withholds them
  assign tbw_cc04h = bw_cc04h && (MUEI || !mue_cc04h);
  // A held fill's write (DI-37) goes next; an unheld one only when nothing
  // else would take the cycle. Both yield to the fold table's port when it
  // holds an entry next cycle, a held one only once (its yd flag), then it
  // wins and the port's entry waits (DI-46, MA rev 192).
  logic [NFW-1:0] yd_q_cc04h;
  logic ywf_cc04h;
  // A held fill waiting past bctl_fill_held_wait's 16 (DI-72, MA rev 239)
  // blocks the hit FIFO's accesses until it is granted: the FIFO stops
  // draining, MIU's entry credits for the bank run out, leads stop, and a
  // cycle with dcu_btag's port and the bank free follows.
  logic hwo_cc04h;
  logic th_cc04h;
  assign thg_cc04h = bfg_cc04h && hf_cc04h && !ywf_cc04h;
`ifdef CCV_CTL_BCTL_REREAD_HELD
  assign th_cc04h = thg_cc04h && !mpa_cc04h;
`else
  assign th_cc04h = thg_cc04h;
`endif
  logic ta_cc04h;
  assign ta_cc04h = bfg_cc04h && !mpa_cc04h && !hf_cc04h && !hwo_cc04h && agc_cc04h;
  logic tx_cc04h;
  assign tx_cc04h = bfg_cc04h && !mpa_cc04h && !hf_cc04h && !agc_cc04h && fp_q_cc04h;
  logic tn_cc04h;
  assign tn_cc04h = bfg_cc04h && !mpa_cc04h && !hf_cc04h && !agc_cc04h && !fp_q_cc04h && lvc_cc04h;
  logic tw_cc04h;
  assign tw_cc04h = bfg_cc04h && !mpa_cc04h && !hf_cc04h && !hwo_cc04h && !agc_cc04h && !fp_q_cc04h && !lvc_cc04h &&
                    wvc_cc04h;
  logic tf_cc04h;
  assign tf_cc04h = th_cc04h || (bfg_cc04h && !mpa_cc04h && !agc_cc04h && !fp_q_cc04h &&
                                 !lvc_cc04h && !wvc_cc04h && af_cc04h && !ywf_cc04h);
  // tf split by the head's victim (DI-256): the fill's write (tfw) or its
  // victim's read (te), each tf's expression again on its own half of ch, so
  // neither is a level below tf (NGD-1).
  logic tfw_cc04h, te_cc04h, thw_cc04h, the_cc04h;
`ifdef CCV_CTL_BCTL_REREAD_HELD
  assign thw_cc04h = bfg_cc04h && hgw_cc04h && !ywf_cc04h && !mpa_cc04h;
  assign the_cc04h = bfg_cc04h && hge_cc04h && !ywf_cc04h && !mpa_cc04h;
`else
  assign thw_cc04h = bfg_cc04h && hgw_cc04h && !ywf_cc04h;
  assign the_cc04h = bfg_cc04h && hge_cc04h && !ywf_cc04h;
`endif
  assign tfw_cc04h = thw_cc04h || (bfg_cc04h && !mpa_cc04h && !agc_cc04h && !fp_q_cc04h &&
                                   !lvc_cc04h && !wvc_cc04h && afw_cc04h && !ywf_cc04h);
  assign te_cc04h  = the_cc04h || (bfg_cc04h && !mpa_cc04h && !agc_cc04h && !fp_q_cc04h &&
                                   !lvc_cc04h && !wvc_cc04h && afe_cc04h && !ywf_cc04h);
  `CCV_ASSERT(bctl_tf_split, tf_cc04h == (tfw_cc04h || te_cc04h) && !(tfw_cc04h && te_cc04h))
  logic tq_cc04h;
  assign tq_cc04h = ta_cc04h || tw_cc04h;
  // Which waiter went: the head, the one to be written, or the bypass.
  logic popq_cc04h;
  assign popq_cc04h = tq_cc04h && qne_cc04h;
  logic popp_cc04h;
  assign popp_cc04h = tq_cc04h && !qne_cc04h && pq_q_cc04h;
  logic popl_cc04h;
  assign popl_cc04h = tq_cc04h && !qne_cc04h && !pq_q_cc04h;
  // The queue's write: the loser written last cycle unless it went now.
  logic push_cc04h;
  assign push_cc04h = pq_q_cc04h && !popp_cc04h;
  // Entry credits (an entry leaves the queue, answered or gone to MLC): a
  // waiter's access; a granted lookup's hit at D2 (a mispredict's re-read
  // reads from its own flops); a miss dcu_mshr placed, its D2 lookup's or
  // its retry's (one outcome a bank a cycle).
  // The queue's pointers and count before this cycle's waiter grant (a
  // relook's miss pops the head; the loser written last cycle pushes):
  // granted, the head pops, or with none queued the loser goes, unpushed.
  logic [WQ-1:0] qhx_cc04h, qh1x_cc04h, qtp_cc04h;
  logic [WQ:0]   qnb_cc04h;
  assign qhx_cc04h  = qh_q_cc04h + WQ'(x4m_cc04h);
  assign qh1x_cc04h = qh_q_cc04h + WQ'(1) + WQ'(x4m_cc04h);
  assign qtp_cc04h  = qt_q_cc04h + WQ'(pq_q_cc04h);
  assign qnb_cc04h  = qn_q_cc04h + (WQ+1)'(pq_q_cc04h) - (WQ+1)'(x4m_cc04h);
  logic e2_cc04h;
  assign e2_cc04h = plc_cc04h;
  // The count owed before the granted hit's credit, which comes late (its
  // stale check): with it, one goes back this cycle and the rest is owed.
  logic e1l_cc04h;
  assign e1l_cc04h = wn_q_cc04h && hit_cc04h && !dst_cc04h;
  logic [WQ+1:0] owb_cc04h;
  assign owb_cc04h = ow_q_cc04h + (WQ+2)'(gq_q_cc04h) + (WQ+2)'(e2_cc04h);

  // The hit FIFO's pointers and count under one gate (CG-1; the module budget
  // after TI-645's common modules). They move only on a push (pq_q), a
  // relook's late miss leaving the head (x4m, from x4_q and xh_q) or a pop,
  // and a pop (tq) needs an entry (with the queue empty tq leaves every one
  // as it is), the bank free (bf, from flops) and a head not stale (hs_q):
  // ta's aged and tw's wv both need !hsk; ta needs aged_q, tw !fp_q and !lv.
  // So the enable is from flops alone: pq_q, x4m, and qn_q != 0 with bf,
  // !hs_q and aged_q || (!fp_q && !lv).
  logic [WQ-1:0] qh_nx_cc04h, qhs_nx_cc04h, qha_nx_cc04h, qhk_nx_cc04h, qt_nx_cc04h;
  logic [WQ:0]   qn_nx_cc04h;
  // The waiter's grant (tq) comes late: it picks between sums from flops.
  assign qh_nx_cc04h  = tq_cc04h && qne_cc04h ? qh1x_cc04h : qhx_cc04h;
  assign qhs_nx_cc04h = tq_cc04h && qne_cc04h ? qh1x_cc04h : qhx_cc04h;
  // (each from its own flops, not qh's: qh is loaded heavily)
  assign qha_nx_cc04h = tq_cc04h && qne_cc04h ? qha_q_cc04h + WQ'(1) + WQ'(x4m_cc04h) : qha_q_cc04h + WQ'(x4m_cc04h);
  assign qhk_nx_cc04h = tq_cc04h && qne_cc04h ? qhk_q_cc04h + WQ'(1) + WQ'(x4m_cc04h) : qhk_q_cc04h + WQ'(x4m_cc04h);
  // (a push into an empty queue popped at once leaves the tail: in the
  // increment, not a hold mux, which synthesis split into a gate of its own)
  assign qt_nx_cc04h  = qt_q_cc04h + WQ'(pq_q_cc04h && !(tq_cc04h && !qne_cc04h));
  assign qn_nx_cc04h  = tq_cc04h ? (qne_cc04h ? qnb_cc04h - 1'b1 : '0) : qnb_cc04h;
  logic qp_en_cc04h;   // (a lead held by its order lets a waiter go)
  // (Nor a store head the store-read hold (sh, or hn: wnd with the queue not
  // empty) or the pin check's gl cycle keeps (kb), all from flops: with
  // them the group changed on 70% of its enabled cycles in high, CG-3. The
  // head's kind is qhw_q, in this gate: kq at qh, as kq[qhk] past CG-2's 8.)
  logic qhw_q_cc04h;
  logic qps_cc04h;
  assign qps_cc04h = qhw_q_cc04h &&
                     ((!SNH && (sh_q_cc04h || hn_q_cc04h)) || (!SPI && gl_q_cc04h));
  assign qp_en_cc04h = rst_r01h || pq_q_cc04h || (x4_q_cc04h && !xh_q_cc04h) ||
                     (qne_cc04h && bf_cc04h && !hs_q_cc04h && !hnw_q_cc04h &&
                      !sgd_q_cc04h[GAP-5] && !bhq_q_cc04h &&
                      (aged_q_cc04h || !fp_q_cc04h) && !qps_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (qp_en_cc04h) begin
      if (rst_r01h) begin
        qh_q_cc04h  <= '0;
        qhs_q_cc04h <= '0;
        qha_q_cc04h <= '0;
        qhk_q_cc04h <= '0;
        qt_q_cc04h  <= '0;
        qn_q_cc04h  <= '0;
        qne_q_cc04h <= 1'b0;
        qn1_q_cc04h <= 1'b0;
        qhw_q_cc04h <= 1'b0;
      end else begin
        qh_q_cc04h  <= qh_nx_cc04h;
        qhs_q_cc04h <= qhs_nx_cc04h;
        qha_q_cc04h <= qha_nx_cc04h;
        qhk_q_cc04h <= qhk_nx_cc04h;
        qt_q_cc04h  <= qt_nx_cc04h;
        qn_q_cc04h  <= qn_nx_cc04h;
        qne_q_cc04h <= qn_nx_cc04h != '0;
        qn1_q_cc04h <= qn_nx_cc04h > (WQ+1)'(1);
        // (with the gate shut nothing pushes and the head stays: kq[qh] holds)
        qhw_q_cc04h <= pq_q_cc04h && qt_q_cc04h == qh_nx_cc04h ? kp_q_cc04h : kq_q_cc04h[qh_nx_cc04h];
      end
    end
  end
  // A lead never takes the bank past an older store of its set (DI-189 (1)):
  // at its D1, no store in the hit FIFO or to be written names its set.
  logic [QD-1:0] lko_cc04h;
  always_comb begin
    for (int e = 0; e < QD; e++)
      lko_cc04h[e] = qin_cc04h[e] && kq_q_cc04h[e] && qa_q_cc04h[e][WWY +: WR] == set_q_cc03h;
  end
  // A store lead's kept access answers nothing: at D2, sal (its kind) and
  // the lead's answer never meet (MA rev 515 (i)); nor does a lead the order
  // compare held (hl, DI-190 (A)).
  `CCV_ASSERT(bctl_store_no_answer, !((sal_q_cc04h || hl_q_cc04h) && (wn_q_cc04h || aown_q_cc04h)))
  // The order on what answers (MA rev 516 (i)): a held lead keeps its access.
  `CCV_ASSERT(bctl_lead_order, !(gn_q_cc04h && !lbk_q_cc04h && !drop_q_cc03h &&
              (|lko_cc04h || (pq_q_cc04h && kp_q_cc04h && pa_q_cc04h[WWY +: WR] == set_q_cc03h))))
  // No store read is granted while dcu_park holds an old entry (MA rev 569 (4c)).
  `CCV_ASSERT(bctl_old_store, POS || !((pold_cc04h || pkw_cc04h) && tq_cc04h && kw_cc04h))
  // No store read is granted while a late answer is before its rarb decision (MA rev 575).
  `CCV_ASSERT(bctl_store_hold, !(hz_cc04h && tq_cc04h && kw_cc04h))
  // ccv_dcu's loops into this module (CCV-L23, rtl/dcu/ccv_dcu.feedback.json): each input read
  // ahead of its writer's stage is guarded here. bk0/bk1 (dcu_bord's book, flopped into bkq): no
  // store read goes past it (store-nobook). mue (dcu_bstm's merge-read UE at W - 1): the booked
  // write it covers has no ce or we (mue-ignored). pcap (dcu_park's cap): no lookup, wake or aged
  // retry is taken while it holds (nocap).
  `CCV_ASSERT(bctl_store_booked, !(tq_cc04h && kw_cc04h && !bkq_q_cc04h))
  `CCV_ASSERT(bctl_mue_withholds, !(mue_cc04h && tbw_cc04h))
  `CCV_ASSERT(bctl_cap_holds, !(pcap_cc04h && (lvc_cc04h || wvc_cc04h || agc_cc04h)))
  `CCV_ASSERT(bctl_qhw, !qne_cc04h || qhw_q_cc04h == kq_q_cc04h[qhk_q_cc04h])
  `CCV_ASSERT(bctl_qp_gated, qp_en_cc04h || (qh_nx_cc04h == qh_q_cc04h && qhs_nx_cc04h == qhs_q_cc04h &&
              qha_nx_cc04h == qha_q_cc04h && qhk_nx_cc04h == qhk_q_cc04h && qt_nx_cc04h == qt_q_cc04h && qn_nx_cc04h == qn_q_cc04h))

  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      gn_q_cc04h <= 1'b0;
      lbk_q_cc04h <= 1'b0;
      bkq_q_cc04h <= 1'b1;
      gno_q_cc04h <= 1'b0;
      gqo_q_cc04h <= 1'b0;
      gro_q_cc04h <= 1'b0;
      gxo_q_cc04h <= 1'b0;
      fxv_q_cc04h <= 1'b0;
      gnc_q_cc04h <= 1'b0;
      gncx_q_cc04h <= 1'b0;
      cex_q_cc04h <= 1'b0;
      wex_q_cc04h <= 1'b0;
      gxg_q_cc04h <= 1'b0;
      ceo_q_cc04h <= 1'b0;
      gfo_q_cc04h <= 1'b0;
      weo_q_cc04h <= 1'b0;
      gfd_q_cc04h <= 1'b0;
      wei_q_cc04h <= 1'b0;
      gfi_q_cc04h <= 1'b0;
      gxi_q_cc04h <= 1'b0;
      aged_q_cc04h <= 1'b0;
      fp_q_cc04h <= 1'b0;
      gq_q_cc04h <= 1'b0;
      gqx_q_cc04h <= 1'b0;
      gta_q_cc04h <= 1'b0;
      gr_q_cc04h <= 1'b0;
      gx_q_cc04h <= 1'b0;
      gb_q_cc04h <= 1'b0;
      gbo_q_cc04h <= 1'b0;
      gbi_q_cc04h <= 1'b0;
      mph_q_cc04h <= 1'b0;
      bhq_q_cc04h <= 1'b0;
      pkq_q_cc04h <= 1'b0;
      gp_q_cc04h <= 1'b0;
      gpo_q_cc04h <= 1'b0;
      gpm_q_cc04h <= 1'b0;
      bkw_q_cc04h <= 1'b0;
      wn_q_cc04h <= 1'b0;
      lq_q_cc04h <= 1'b0;
      puo_q_cc04h <= 1'b0;
      pq_q_cc04h <= 1'b0;
      tsa_q_cc04h <= '0;
      tsb_q_cc04h <= '0;
      ts_q_cc04h <= '0;
      oq_q_cc04h <= 1'b0;
      avl_q_cc04h <= 1'b0;
      aown_q_cc04h <= 1'b0;
      pu_q_cc04h <= 1'b0;
      hn_q_cc04h <= 1'b0;
      sh_q_cc04h <= 1'b1;
      gl_q_cc04h <= 1'b1;
    end else begin
      gn_q_cc04h <= tn_cc04h;
      lbk_q_cc04h <= lblk_cc04h;
      bkq_q_cc04h <= (gq_q_cc04h && gwk_q_cc04h) ? bk1_cc04h : bk0_cc04h;
      gno_q_cc04h <= tn_cc04h;
      gqo_q_cc04h <= tq_cc04h;
      gro_q_cc04h <= tr_cc04h;
      gxo_q_cc04h <= tx_cc04h;
      fxv_q_cc04h <= fxv_cc03h;
      gnc_q_cc04h <= tn_cc04h;
      gncx_q_cc04h <= tn_cc04h;
      cex_q_cc04h <= tq_cc04h || tr_cc04h || tx_cc04h || tf_cc04h || tbw_cc04h || tp_cc04h;
      wex_q_cc04h <= (tx_cc04h && fw_q_cc04h) || tfw_cc04h || tbw_cc04h;
      gxg_q_cc04h <= tx_cc04h;
      ceo_q_cc04h <= tq_cc04h || tr_cc04h || tx_cc04h || tf_cc04h || tbw_cc04h || tp_cc04h;
      gfo_q_cc04h <= tf_cc04h;
      weo_q_cc04h <= (tx_cc04h && fw_q_cc04h) || tfw_cc04h || tbw_cc04h;
      gfd_q_cc04h <= tfw_cc04h;
      wei_q_cc04h <= (tx_cc04h && fw_q_cc04h) || tfw_cc04h || tbw_cc04h;
      gfi_q_cc04h <= tfw_cc04h;
      gxi_q_cc04h <= tx_cc04h;
      aged_q_cc04h <= (popq_cc04h || x4m_cc04h) ? ag1_cc04h : (aged_q_cc04h || ag0_cc04h);
      fp_q_cc04h <= (fp_q_cc04h || fxv_q_cc04h) && !tx_cc04h;
      gq_q_cc04h <= tq_cc04h;
      gqx_q_cc04h <= tq_cc04h;
      gta_q_cc04h <= ta_cc04h;
      gr_q_cc04h <= tr_cc04h;
      gx_q_cc04h <= tx_cc04h;
      gb_q_cc04h <= tb_cc04h;
      gbo_q_cc04h <= tb_cc04h;
      gbi_q_cc04h <= tb_cc04h;
      mph_q_cc04h <= mpa_cc04h && !tr_cc04h;
      bhq_q_cc04h <= bh_cc04h;
      pkq_q_cc04h <= pkw_cc04h;
      gp_q_cc04h <= tp_cc04h;
      gpo_q_cc04h <= tp_cc04h;
      gpm_q_cc04h <= tp_cc04h;
      // A booked write's access at G + 1 to G + 3 (the model's): bw at G
      // (bhq), bh at G and at G + 1, each a step down the chain, a cycle on.
      bkw_q_cc04h <= bke_cc04h[GAP-3] || bke_cc04h[GAP-4] || bke_cc04h[GAP-5];
      // A store lead keeps its access but answers nothing (DI-189 (5), MA rev
      // 515): its D3 data is dropped by its kind, and only its ack leaves, on
      // the ack lane (sal, sav). A lead the order compare held (lbk) is
      // cancelled the same way, a loser with no store bit (DI-190 (A)).
      wn_q_cc04h <= gn_q_cc04h && !drop_q_cc03h && (SANS || !st_cc03h) && !lbk_q_cc04h;
      lq_q_cc04h <= v_cc03h && (!gn_q_cc04h || st_cc03h || lbk_q_cc04h) && !drop_q_cc03h;
      // wn or lq, for dcu_btag (pu: a demand's D2; NGD-7)
      puo_q_cc04h <= (gn_q_cc04h && !drop_q_cc03h && (SANS || !st_cc03h) && !lbk_q_cc04h) ||
                     (v_cc03h && (!gn_q_cc04h || st_cc03h || lbk_q_cc04h) && !drop_q_cc03h);
      pq_q_cc04h <= (lh_cc04h && !popl_cc04h) || lhs_cc04h;
      ts_q_cc04h <= ts_q_cc04h + 1'b1;
      tsa_q_cc04h <= tsa_q_cc04h + 1'b1;
      tsb_q_cc04h <= tsb_q_cc04h + 1'b1;
      oq_q_cc04h <= (gq_q_cc04h && !gwk_q_cc04h) || gr_q_cc04h || gp_q_cc04h;   // a store read answers nothing
      avl_q_cc04h <= (gq_q_cc04h && !gwk_q_cc04h) || gr_q_cc04h || gp_q_cc04h || (gn_q_cc04h && !drop_q_cc03h && (SANS || !st_cc03h) && !lbk_q_cc04h);
      aown_q_cc04h <= gn_q_cc04h && !drop_q_cc03h && (SANS || !st_cc03h) && !lbk_q_cc04h;
      pu_q_cc04h <= (wn_q_cc04h || lq_q_cc04h) && hit_cc04h;
      hn_q_cc04h <= popq_cc04h || popp_cc04h || x4_q_cc04h || (wnd_cc04h && !ga_en_cc04h);
      sh_q_cc04h <= shn_cc04h;
      gl_q_cc04h <= ga_en_cc04h;
    end
  end

  // The next access's {set, way} and answer fields (a new lookup's come
  // from its pipeline, dcu_fix's from its pins). The re-read's: the D2
  // lookup's, written under its own flop (wn). A waiter's, written from flops
  // (CG-5) when the bank may be free and a waiter may go: never in a cycle
  // whose access is a waiter's, the re-read's or dcu_fix's; with only queued
  // waiters, only when the head is new (a pop) or the D2 loser may be the
  // next, and again when the bank kept it from being written.
  logic r_en_cc04h;
  assign r_en_cc04h = wn_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (r_en_cc04h) begin
      ra_q_cc04h    <= {set_q_cc04h, hw_cc04h};
      raxd_q_cc04h  <= pdec(set_q_cc04h);
      raxo_q_cc04h  <= WAYS'(1) << hw_cc04h;
      rrid_q_cc04h  <= rid_q_cc04h;
      rslot_q_cc04h <= slot_q_cc04h;
    end
  end
  assign lb_cc04h    = lq_q_cc04h && !qne_cc04h && !pq_q_cc04h;   // the D2 loser may be next
  assign wnd_cc04h    = hn_q_cc04h || lb_cc04h;
  assign ga_en_cc04h = !(gq_q_cc04h || gr_q_cc04h || gx_q_cc04h) && wnd_cc04h;
  // The store-read hold's next (from flops): the set ga holds next cycle
  // against each late answer that will be between its access and its rarb
  // decision then (a load waiter's or a re-read's access now, one at G+1
  // now, one at av now; the park's answer is on its slot, never held).
  assign shs_cc04h = ga_en_cc04h ? wa_cc04h[WWY +: WR] : ga_q_cc04h[WWY +: WR];
  assign shn_cc04h = (gq_q_cc04h && !gwk_q_cc04h && shs_cc04h == ga_q_cc04h[WWY +: WR]) ||
                     (gr_q_cc04h && shs_cc04h == ra_q_cc04h[WWY +: WR]) ||
                     (oq_q_cc04h && !op_q_cc04h && shs_cc04h == oset_q_cc04h) ||
                     (avz_q_cc04h && alatez_q_cc04h && shs_cc04h == aset_q_cc04h);
  logic [WQ-1:0] wae_cc04h;           // the waiter's queue entry
  assign wae_cc04h = qne_cc04h ? qe_q_cc04h[qh_q_cc04h] : pq_q_cc04h ? pe_q_cc04h : ei_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (ga_en_cc04h) begin
      gae_q_cc04h   <= wae_cc04h;
      ga_q_cc04h    <= wa_cc04h;
      gao_q_cc04h   <= wa_cc04h;
      gas_q_cc04h   <= wa_cc04h[WWY +: WR];
      gaxd_q_cc04h  <= pdec(wa_cc04h[WWY +: WR]);
      gaxo_q_cc04h  <= WAYS'(1) << wa_cc04h[WWY-1:0];
      grid_q_cc04h  <= wrid_cc04h;
      gslot_q_cc04h <= wslot_cc04h;
      gdl_q_cc04h   <= wdl_cc04h;
      gwk_q_cc04h   <= kw_cc04h;
      gwko_q_cc04h  <= kw_cc04h;
    end
  end
  // The store read's {set, way} and entry, a cycle after its access (G + 1),
  // for dcu_bord (under its own flops: the access's; the valid clears a
  // cycle on).
  logic sg_en_cc04h;
  assign sg_en_cc04h = rst_r01h || (gq_q_cc04h && gwk_q_cc04h) || sgv_q_cc04h || sg2v_q_cc04h ||
                       |sgd_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (sg_en_cc04h) begin
      sgv_q_cc04h <= !rst_r01h && gq_q_cc04h && gwk_q_cc04h;
      sga_q_cc04h <= ga_q_cc04h;
      sgao_q_cc04h <= ga_q_cc04h;
      sg2v_q_cc04h <= !rst_r01h && sgv_q_cc04h;
      sgd_q_cc04h  <= {(GAP-4){!rst_r01h}} & ((GAP-4)'({sgd_q_cc04h, sg2v_q_cc04h}));
      sg2s_q_cc04h <= sga_q_cc04h[WWY +: WR];
      sgi_q_cc04h <= esti_q_cc04h[gae_q_cc04h];
    end
  end


  // The park's request, captured while it wants (a cycle on: at G + 1 the
  // go's slot is valid, and the request holds until want drops at G + 2).
  logic pkq_en_cc04h;
  assign pkq_en_cc04h = rst_r01h || pkq_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (pkq_en_cc04h) begin
      prs_q_cc04h   <= pkr_set_cc04h;
      prw_q_cc04h   <= pkr_way_cc04h;
      kid_q_cc04h  <= pkr_rid_cc04h;
      kslot_q_cc04h <= pks_cc04h;
    end
  end
  // The answer's fields a cycle after a waiter's or re-read's access.
  logic [WTS-1:0] oag_cc04h;           // now less the waiter's deadline, plus one
  assign oag_cc04h = ts_q_cc04h[WTS-1:0] - gdl_q_cc04h + WTS'(1);
  logic o_en_cc04h;
  assign o_en_cc04h = gq_q_cc04h || gr_q_cc04h || gp_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (o_en_cc04h) begin
      orid_q_cc04h  <= gp_q_cc04h ? kid_q_cc04h : gr_q_cc04h ? rrid_q_cc04h : grid_q_cc04h;
      oslot_q_cc04h <= gp_q_cc04h ? kslot_q_cc04h : gr_q_cc04h ? rslot_q_cc04h : gslot_q_cc04h;
      op_q_cc04h    <= gp_q_cc04h;
      oset_q_cc04h  <= gr_q_cc04h ? ra_q_cc04h[WWY +: WR] : ga_q_cc04h[WWY +: WR];
      // A waiter's answer launches two cycles on; the model ranks it aged
      // when CCV_DCU_BANK_AGE has passed from its lookup's D by then
      // (sim/dcu/dcu_core.cpp, the late answers' rank): its deadline less
      // one, now. A re-read is a new lookup's, answered within a few
      // cycles of its D, never so old.
      // The aged head's grant is aged whatever its stamp reads: a head
      // starved 2^(WTS-1) cycles past its deadline wraps.
      // The park's answer is on its promised slot, never aged.
      oage_q_cc04h  <= !gr_q_cc04h && !gp_q_cc04h && (gta_q_cc04h || !oag_cc04h[WTS-1]);
    end
  end
  logic a_en_cc04h;
  assign a_en_cc04h = oq_q_cc04h || wn_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (a_en_cc04h) begin
      arid_q_cc04h  <= oq_q_cc04h ? orid_q_cc04h : rid_q_cc04h;
      aslot_q_cc04h <= oq_q_cc04h ? oslot_q_cc04h : slot_q_cc04h;
      // (the park's answer is on its slot: alate clear, rarb's own lane)
      alate_q_cc04h <= oq_q_cc04h && !op_q_cc04h;
      alatez_q_cc04h <= oq_q_cc04h && !op_q_cc04h;
      aset_q_cc04h  <= oset_q_cc04h;
      aage_q_cc04h  <= oq_q_cc04h && oage_q_cc04h;
    end
  end

  // The loser that hit, its entry captured at D2 (under its own flop).
  // A granted lookup that went stale is captured the same way (wn).
  logic p_en_cc04h;
  assign p_en_cc04h = lq_q_cc04h || wn_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (p_en_cc04h) begin
      pe_q_cc04h    <= ei_q_cc04h;
      prid_q_cc04h  <= rid_q_cc04h;
      pslot_q_cc04h <= slot_q_cc04h;
      pa_q_cc04h    <= {set_q_cc04h, hw_cc04h};
      pts_q_cc04h   <= ts_q_cc04h[WTS-1:0] + WTS'(AGE - 3);   // the deadline
      ps_q_cc04h    <= lhs_cc04h;                              // stale (read only with pq)
      kp_q_cc04h    <= lq_q_cc04h && kd2_q_cc04h;                 // a store
    end
  end

  // The queue's entries: one clock gate each, written from the captured loser;
  // the head's {set, way} again by its relook's hit (R+4).
  assign x4h_cc04h = x4_q_cc04h && xh_q_cc04h;
  assign x4m_cc04h = x4_q_cc04h && !xh_q_cc04h;
  for (genvar e = 0; e < QD; e++) begin : g_q
    logic q_en_cc04h, qa_en_cc04h, qx_cc04h;
    assign q_en_cc04h  = pq_q_cc04h && qt_q_cc04h == WQ'(e);
    assign qx_cc04h    = x4h_cc04h && qh_q_cc04h == WQ'(e);
    assign qa_en_cc04h = q_en_cc04h || qx_cc04h;
    always_ff @(posedge dcu_core_clk) begin
      if (q_en_cc04h) begin
        qrid_q_cc04h[e]  <= prid_q_cc04h;
        qslot_q_cc04h[e] <= pslot_q_cc04h;
        qts_q_cc04h[e]   <= pts_q_cc04h;
        qe_q_cc04h[e]    <= pe_q_cc04h;
        kq_q_cc04h[e]    <= kp_q_cc04h;
      end
    end
    assign qw_cc04h[e] = q_en_cc04h;
    always_ff @(posedge dcu_core_clk) begin
      if (qa_en_cc04h) begin
        qa_q_cc04h[e] <= qx_cc04h ? {xsi_q_cc04h, xw_q_cc04h} : pa_q_cc04h;
      end
    end
  end

  // ---- tag-stale marking and the relook (DI-70) ------------------------------
  // The last fill write's {set, way}, and whether it was one or two cycles
  // back (a bank's accesses are two cycles apart, AR 364, so one address
  // serves both).
  logic kwa_en_cc04h;
  assign kwa_en_cc04h = rst_r01h || gfs_q_cc04h || kw1_q_cc04h || kw2_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (kwa_en_cc04h) begin
      kwa_q_cc04h <= {wfs_q_cc04h, wfw_q_cc04h};   // read only one, two cycles after W, unchanged till then
      kw1_q_cc04h <= !rst_r01h && gfs_q_cc04h;
      kw2_q_cc04h <= !rst_r01h && kw1_q_cc04h;
    end
  end
  // The stale flags: a push takes the loser's (and a write now to its way);
  // the head's relook hit takes its new way's (written at R+1 to R+4); a
  // write at W marks every entry naming its {set, way}.
  logic [QD-1:0]  qsn_cc04h;
  logic           xsn_cc04h;          // the relook's new way is stale already
  assign xsn_cc04h = xst_q_cc04h || (gfs_q_cc04h && {xsi_q_cc04h, xw_q_cc04h} == wfk_q_cc04h);
  // The flags are one clock gate, enabled only when one changes (CG-3):
  // a stale push, the relook's result (a hit's new flag; a miss clears the
  // head it pops, so an entry outside the queue is never marked) and, a
  // cycle after a write at W, the marks of every entry in the queue that
  // named its {set, way} (mkv: one did, a flop). The head's flag below sees
  // the write at once; the rest only at W+1, when nothing else reads them.
  always_comb begin
    for (int e = 0; e < QD; e++) qin_cc04h[e] = {1'b0, WQ'(WQ'(e) - qhs_q_cc04h)} < qn_q_cc04h;
  end
  logic [QD-1:0] qmw_cc04h, qml_cc04h;   // marked by the write now; by the one a cycle back
  always_comb begin
    for (int e = 0; e < QD; e++) begin
      qmw_cc04h[e] = qin_cc04h[e] && !qs_q_cc04h[e] && qa_q_cc04h[e] == wfk_q_cc04h;
      qml_cc04h[e] = kw1_q_cc04h && qa_q_cc04h[e] == kwa_q_cc04h;   // in the queue or not (the
                                         // head's flag reads only entries in it); qs's, in it
    end
  end
  logic mkv_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) mkv_q_cc04h <= 1'b0;
    else          mkv_q_cc04h <= !NOSTALE && gfs_q_cc04h &&
                                 (|qmw_cc04h || (pq_q_cc04h && pa_q_cc04h == wfk_q_cc04h));
  end
  always_comb begin
    for (int e = 0; e < QD; e++)
      qsn_cc04h[e] = (pq_q_cc04h && qt_q_cc04h == WQ'(e)) ? ps_q_cc04h :
                     (x4_q_cc04h && qhs_q_cc04h == WQ'(e)) ? !NOSTALE && xh_q_cc04h && xsn_cc04h :
                     qs_q_cc04h[e] || (!NOSTALE && qml_cc04h[e]);
  end
  logic [QD-1:0] qpu_cc04h;           // written by a push or the relook: its own value
  always_comb begin
    for (int e = 0; e < QD; e++)
      qpu_cc04h[e] = (pq_q_cc04h && qt_q_cc04h == WQ'(e)) || (x4_q_cc04h && qhs_q_cc04h == WQ'(e));
  end
  logic ks_en_cc04h;
  assign ks_en_cc04h = rst_r01h || (pq_q_cc04h && ps_q_cc04h) || x4_q_cc04h || mkv_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (ks_en_cc04h) qs_q_cc04h <= rst_r01h ? '0 : qsn_cc04h & (qin_cc04h | ~qml_cc04h | qs_q_cc04h | qpu_cc04h);
  end
  // The head's flag next cycle: the head is this one's (qhx) or, granted,
  // the one behind it (qh1x); the waiter's grant comes late and picks. Each
  // also sees a write at W now (its entry's {set, way}, or the loser's it
  // takes as it is pushed).
  // Each entry's flag as a head would see it, in parallel; then one bit
  // selected at qh, qh + 1 or qh + 2 (a relook's miss pops one, a grant
  // another), the late terms last.
  // (each address compared first, the push's once, then the tail picks)
  logic [QD-1:0] hsx_cc04h, hqw_cc04h;
  logic          hpw_cc04h;
  assign hpw_cc04h = pa_q_cc04h == wfk_q_cc04h;
  always_comb begin
    for (int e = 0; e < QD; e++) begin
      hqw_cc04h[e] = qa_q_cc04h[e] == wfk_q_cc04h;
      hsx_cc04h[e] = qsn_cc04h[e] ||
                     (!NOSTALE && gfs_q_cc04h && !(x4h_cc04h && qhs_q_cc04h == WQ'(e)) &&
                      ((pq_q_cc04h && qt_q_cc04h == WQ'(e)) ? hpw_cc04h : hqw_cc04h[e]));
    end
  end
  logic hs0_cc04h, hs1_cc04h, hs2_cc04h;
  assign hs0_cc04h = hsx_cc04h[qhs_q_cc04h];
  assign hs1_cc04h = hsx_cc04h[qhs_q_cc04h + WQ'(1)];
  assign hs2_cc04h = hsx_cc04h[qhs_q_cc04h + WQ'(2)];
  logic hsa_cc04h, hsb_cc04h;
  assign hsa_cc04h = qnb_cc04h != '0 && (x4m_cc04h ? hs1_cc04h : hs0_cc04h);
  assign hsb_cc04h = qnb_cc04h != (WQ+1)'(1) && (x4m_cc04h ? hs2_cc04h : hs1_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) hs_q_cc04h <= 1'b0;
    else          hs_q_cc04h <= tq_cc04h ? qne_cc04h && hsb_cc04h : hsa_cc04h;
  end
  // The head is held (DI-158): its {set, way} is in the no-park window, so
  // it neither takes the bank nor relooks until the window ends (the fill's
  // write at W marks it stale, as every queued hit naming the way, and it
  // relooks then). The same three candidates as the stale flag, a cycle
  // ahead; a relook's hit names its new way (npx).
  logic hla_cc04h, hlb_cc04h;
  assign hla_cc04h = qnb_cc04h != '0 && (x4m_cc04h ? np1_cc04h : x4_q_cc04h ? npx_cc04h : np0_cc04h);
  assign hlb_cc04h = qnb_cc04h != (WQ+1)'(1) && (x4m_cc04h ? np2_cc04h : np1_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) hnw_q_cc04h <= 1'b0;
    else          hnw_q_cc04h <= tq_cc04h ? qne_cc04h && hlb_cc04h : hla_cc04h;
  end
  // The relook: a stale head asks (xv, from a flop) once nothing of an
  // earlier relook is in flight; dcu_btag takes it in a cycle when no lead
  // names the bank (the same decision both modules make: R), reads at R+1
  // and compares at R+2; its result is on the tag flops at R+3 (no lookup's
  // D2 then), captured with whether its new way is stale already (a write
  // at R+1 to R+3); at R+4 a hit writes the head's way, a miss pops the head
  // into the miss-wait FIFO (no D3 then).
  //
  // The prefetch check (DI-232; MA rev 539: the offer at G, after a stale
  // relook) asks on the same port when no relook is asked or in flight, no
  // check is in flight, the head is not stale, and the bank is idle as far
  // as its flops tell: no entry in the hit FIFO or the miss-wait FIFO (the
  // model checks only a bank that neither goes nor holds a MissW waiter).
  // dcu_pf_bq's head is flopped first (ph: an enable comes only from this
  // module's flops, CG-5), and the ask is valid only if the head is still
  // shown (its line from the input then); dcu_pf_bq is told at once (pop,
  // a flop). Its stages k1 to k3 (R+1 to R+3) are its own, so R+4 is never
  // a relook's: dcu_mshr takes kl at R+2 and the line at R+3, its D2, when
  // dcu_btag's result is the check's. khd: the line is live in a writeback
  // buffer (MA rev 568, on DI-245), compared at k2 from dcu_wb's flops and
  // flopped for R+3, or a dirty victim's on its way there (below); a store-held line is a tag hit, a pending fill is
  // dcu_mshr's entry, and a line sent but not yet acknowledged is its
  // writeback entry's (part 2).
  logic xb_cc04h, xtk_cc04h, xgo_cc04h, pgo_cc04h, pok_cc04h;
  assign xb_cc04h  = x1_q_cc04h || x2_q_cc04h || x3_q_cc04h || x4_q_cc04h ||
                     k1_q_cc04h || k2_q_cc04h || k3_q_cc04h;
  assign xtk_cc04h = xv_q_cc04h && !(|nm_cc01h);
  assign xgo_cc04h = !xv_q_cc04h && !xb_cc04h && hsk_cc04h;
  assign pgo_cc04h = !xv_q_cc04h && !xb_cc04h && !hsk_cc04h && ph_q_cc04h &&
                     qn_q_cc04h == '0 && mn_q_cc04h == '0;
  assign pok_cc04h = pgo_cc04h && phv_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    ph_q_cc04h <= !rst_r01h && phv_cc04h;
  end
  // One clock gate: the ask, the stages and the result, enabled while a
  // relook or a check is asked or in flight, the head is stale, or a
  // prefetch head is shown.
  logic [NWB-1:0] wbm_cc04h;
  for (genvar k = 0; k < NWB; k++) begin : g_wbm
    assign wbm_cc04h[k] = wblv_cc04h[k] && wbpa_cc04h[k*WL +: WL] == kpc_q_cc04h;
  end
  // The victim's hold (MA rev 569, on DI-256): a dirty victim leaves the
  // tags at its fill's write (W; dcu_btag's RMW writes at W + 1, so a read
  // from W + 2 misses it) and is live in dcu_wb only from W + 4 (btag's
  // pulse at W + 2, wb's capture at W + 3, its live bit a cycle on). A
  // check whose k2 is W + 2 or W + 3 (its read at W + 1, which no read
  // takes, or W + 2) is held if its set is the victim's: a check of
  // another line of the set is dropped too, which costs a prefetch and
  // nothing else. evh: the head's EvictR is granted (gev, G) and its write
  // is not yet (gfa, W, the head's next grant); vf1 and vf2 carry W's set
  // (wfs, valid at W) to W + 1 and W + 2, which a check at k1 reads (its k2
  // a cycle on). One gate, open from flops alone (CG-5); every flop in it
  // loads at every open, so it is one group.
  logic           evh_q_cc04h;
  logic [1:0]     vfv_q_cc04h;
  logic [WR-1:0]  vfs_q_cc04h [2];
  logic           vf_en_cc04h;
  assign vf_en_cc04h = rst_r01h || gev_q_cc04h || gfa_q_cc04h || |vfv_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (vf_en_cc04h) begin
      evh_q_cc04h    <= !rst_r01h && !gfa_q_cc04h && (gev_q_cc04h || evh_q_cc04h);
      vfv_q_cc04h    <= {2{!rst_r01h}} & {vfv_q_cc04h[0], gfa_q_cc04h && evh_q_cc04h};
      vfs_q_cc04h[0] <= wfs_q_cc04h;
      vfs_q_cc04h[1] <= vfs_q_cc04h[0];
    end
  end
  // The match, a cycle early: at k1 (W + 1 or W + 2), from what vf1 and
  // vf2 carry now, against the check's own copy of its set (kvs, from the
  // ask's payload; stable from the ask to k3: xb), into vfm at k2. Off
  // kpc's and khd's own cones (NGD).
  logic [WR-1:0] kvs_q_cc04h;
  logic vfm_q_cc04h;
  logic khd_q_cc04h;
  logic khd_d_cc04h;   // khd's next value: a check's line live in a writeback buffer (wbm) is held
  assign khd_d_cc04h = !rst_r01h && !KHD0 && (vfm_q_cc04h || (k2_q_cc04h && |wbm_cc04h));
  logic xr_en_cc04h;
  assign xr_en_cc04h = rst_r01h || xv_q_cc04h || xb_cc04h || hs_q_cc04h || ph_q_cc04h;
  // ccv_dcu's loop from dcu_wb (wblv, wbpa; CCV-L23): a check that finds its line in a writeback
  // buffer holds it (khd0).
  `CCV_ASSERT(bctl_khd_wb, !(xr_en_cc04h && k2_q_cc04h && |wbm_cc04h && !khd_d_cc04h))
  always_ff @(posedge dcu_core_clk) begin
    if (xr_en_cc04h) begin
      xv_q_cc04h  <= !rst_r01h && (xv_q_cc04h ? !xtk_cc04h : xgo_cc04h || pok_cc04h);
      xvo_q_cc04h <= !rst_r01h && (xv_q_cc04h ? !xtk_cc04h : xgo_cc04h || pok_cc04h);
      pp_q_cc04h  <= !rst_r01h && pok_cc04h;
      k1_q_cc04h  <= !rst_r01h && xtk_cc04h && xk_q_cc04h;
      k2_q_cc04h  <= !rst_r01h && k1_q_cc04h;
      kl_q_cc04h  <= !rst_r01h && k1_q_cc04h;
      k3_q_cc04h  <= !rst_r01h && k2_q_cc04h;
      vfm_q_cc04h <= !rst_r01h && !NOVF && k1_q_cc04h &&
                     ((vfv_q_cc04h[0] && vfs_q_cc04h[0] == kvs_q_cc04h) ||
                      (vfv_q_cc04h[1] && vfs_q_cc04h[1] == kvs_q_cc04h));
      khd_q_cc04h <= khd_d_cc04h;
      x1_q_cc04h  <= !rst_r01h && xtk_cc04h && !xk_q_cc04h;
      x2_q_cc04h  <= !rst_r01h && x1_q_cc04h;
      x3_q_cc04h  <= !rst_r01h && x2_q_cc04h;
      x4_q_cc04h  <= !rst_r01h && x3_q_cc04h;
      // Its result, captured at R+3 and read only at R+4.
      xh_q_cc04h  <= hit_cc04h;
      xw_q_cc04h  <= hw_cc04h;
      xst_q_cc04h <= hit_cc04h &&
                     (((kw1_q_cc04h || kw2_q_cc04h) && xsi_q_cc04h == kwa_q_cc04h[WWY +: WR] &&
                       way_cc04h[kwa_q_cc04h[WWY-1:0]]) ||
                      (gfs_q_cc04h && xsi_q_cc04h == wfs_q_cc04h && |(way_cc04h & wfo_q_cc04h)) ||
                      |(way_cc04h & xk3_q_cc04h));
      // A write at R itself (its tag at R+1, the read's edge: DI-72), from
      // kwa at R+2, before a later write takes it.
      xk3_q_cc04h <= (WAYS'(1) << kwa_q_cc04h[WWY-1:0]) &
                     {WAYS{!NARROW && kw2_q_cc04h && xsi_q_cc04h == kwa_q_cc04h[WWY +: WR]}};
    end
  end
  // The ask's payload, from the head's flops (its set, its entry's line).
  // A check's: its line's set and line, from dcu_pf_bq's head.
  logic xa_en_cc04h;
  assign xa_en_cc04h = xgo_cc04h || pgo_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (xa_en_cc04h) begin
      xk_q_cc04h <= !xgo_cc04h;
      xs_q_cc04h <= xgo_cc04h ? qa_q_cc04h[qh_q_cc04h][WWY +: WR] : phla_cc04h[NB +: WR];
      xsi_q_cc04h <= xgo_cc04h ? qa_q_cc04h[qh_q_cc04h][WWY +: WR] : phla_cc04h[NB +: WR];
      xe_q_cc04h <= qe_q_cc04h[qh_q_cc04h];
      xl_q_cc04h <= xgo_cc04h ? epa_q_cc04h[qe_q_cc04h[qh_q_cc04h]] : phla_cc04h;
      kpa_q_cc04h <= xgo_cc04h ? epa_q_cc04h[qe_q_cc04h[qh_q_cc04h]] : phla_cc04h;
      kpc_q_cc04h <= xgo_cc04h ? epa_q_cc04h[qe_q_cc04h[qh_q_cc04h]] : phla_cc04h;
      kvs_q_cc04h <= phla_cc04h[NB +: WR];
    end
  end
  `CCV_ASSERT(bctl_pf_one, !(k1_q_cc04h || k2_q_cc04h || k3_q_cc04h) || !(x1_q_cc04h || x2_q_cc04h || x3_q_cc04h || x4_q_cc04h))

  // ---- the queue entries (slice 2: DI-34 (3), DI-36) --------------------------
  // Every lookup the bank takes holds an entry from its D1 until it leaves
  // (answered, or placed in a miss buffer): MIU's entry credit for it
  // guarantees one (CCV_DCU_BANK_QDEPTH). The entry is the lowest free one,
  // picked a cycle ahead; its payload is written at D1 from its slot's
  // dcu_cap flops under the bank's own flop of the lookup (CG-5), and it is
  // valid unless dropped. (D1, not D0: the pick is bank state, and the
  // lookup's own D0 stage cannot read it.) At D3, from flops of D2: a hit leaves (a loser that hit
  // waits in the hit FIFO above, with its own copy of what its access
  // needs); a miss dcu_mshr placed leaves; one that waits, or one this bank
  // held back because it holds a waiter (bank order), is marked miss-wait
  // with its cause and joins the bank's miss-wait FIFO.
  function automatic logic [WQ-1:0] encq(input logic [QD-1:0] oh);
    encq = '0;
    for (int e = 0; e < QD; e++) if (oh[e]) encq = encq | WQ'(e);
  endfunction
  function automatic logic [QD-1:0] lowq(input logic [QD-1:0] m);
    for (int e = 0; e < QD; e++) begin
      lowq[e] = m[e];
      for (int j = 0; j < e; j++) lowq[e] = lowq[e] && !m[j];
    end
  endfunction
  logic [QD-1:0]   ev_q_cc04h;       // valid
  logic [QD-1:0]   mw_q_cc04h;       // miss-wait
  logic [2*QD-1:0] mc_q_cc04h;       // its cause (owhy's code)
  logic [QD-1:0]   fe_q_cc04h;       // the next entry: the lowest free (one-hot)
  logic [WI-1:0]   erid_q_cc04h [QD];
  logic [1:0]      eop_q_cc04h  [QD];
  logic            eexc_q_cc04h [QD];
  logic [WF-1:0]   efld_q_cc04h [QD];
  assign fei_cc04h = encq(fe_q_cc04h);
  // The D1 lookup's payload, from its slot's dcu_cap.
  logic [WL-1:0] pas_cc03h;
  logic [1:0]    ops_cc03h;
  logic          excls_cc03h;
  logic [WF-1:0] folds_cc03h;
  always_comb begin
    pas_cc03h   = '0;
    ops_cc03h   = '0;
    excls_cc03h = 1'b0;
    folds_cc03h = '0;
    // MIU's coh_op as the model decodes it (dcu_block.cpp, decode()).
    for (int s = 0; s < SLOTS; s++)
      if (pk_q_cc03h[s]) begin
        pas_cc03h   = pas_cc03h | pa_cc03h[s*WL +: WL];
        ops_cc03h   = ops_cc03h | (coh_cc03h[s*WC +: WC] == WC'(0) ? 2'd0 :
                                   coh_cc03h[s*WC +: WC] == WC'(2) ? 2'd1 : 2'd2);
        excls_cc03h = excls_cc03h | excl_cc03h[s];
        folds_cc03h = folds_cc03h | fold_cc03h[s*WF +: WF];
      end
  end
  assign st_cc03h = v_cc03h && !drop_q_cc03h && ops_cc03h == 2'd2;
  for (genvar e = 0; e < QD; e++) begin : g_e
    logic e_en_cc04h;
    assign e_en_cc04h = v_cc03h && fe_q_cc04h[e];
    always_ff @(posedge dcu_core_clk) begin
      if (e_en_cc04h) begin
        epa_q_cc04h[e]  <= pas_cc03h;
        erid_q_cc04h[e] <= rid_q_cc03h;
        eop_q_cc04h[e]  <= ops_cc03h;
        eexc_q_cc04h[e] <= excls_cc03h;
        efld_q_cc04h[e] <= folds_cc03h;
        esti_q_cc04h[e] <= sti_cc03h;
      end
    end
  end

  // D2's lookup to dcu_mshr, presented unless the bank holds a waiter by
  // then: one marked by D3 this cycle, or the D2 lookup now held back that
  // missed. (One that dcu_mshr makes wait at D3 this cycle is its own
  // bank order: its outcome flops.) A copy drives the output (keep).
  (* keep *) logic dv_q_cc04h;
  (* keep *) logic dvo_q_cc04h;
  // D3: the D2 lookup's record: there was one, it missed, it was presented.
  logic d3v_q_cc04h, d3m_q_cc04h, d3p_q_cc04h;
  logic d3w_q_cc04h;                   // it went to the hit FIFO (its entry stays)
  logic [WQ-1:0] d3e_q_cc04h;
  // The retry: granted (R+1), its D2 (R+2), its outcome (R+3).
  logic gnt_cc04h;
  assign gnt_cc04h = rgv_cc04h && rgb_cc04h == WB'(bank_cr00h);
  logic rg1_q_cc04h, rg2_q_cc04h;
  // The miss-wait FIFO: entry indices, oldest first.
  logic [WQ*QD-1:0] mq_q_cc04h;
  logic [WQ-1:0]    mh_q_cc04h, mt_q_cc04h;
  logic [WQ-1:0]    mh1_q_cc04h;      // mh + 1, kept (off the head's load path)
  logic [QD-1:0]    mh1o_q_cc04h;     // mh1 one-hot: the next head's index read as an AND-OR, not a 16:1 mux (NGD-1)
  // (mn_q_cc04h, the FIFO's count, is declared with the relook's flops)
  logic [WQ-1:0]    pwi_q_cc04h;      // the last push's entry, written a cycle on
  // The head's offer, its stamp and its payload (from flops: DI-35).
  logic             rov_q_cc04h;
  logic [WRS-1:0]   hst_q_cc04h;
  logic [WQ-1:0]    hix_q_cc04h;      // the head's entry
  logic [WL-1:0]    ypa_q_cc04h;
  logic [WI-1:0]    yrid_q_cc04h;
  logic [1:0]       yop_q_cc04h;
  logic             yexc_q_cc04h;
  logic [WF-1:0]    yfld_q_cc04h;
  logic [WST-1:0]   ysti_q_cc04h;

  // D3's events, from the record and dcu_mshr's outcome.
  logic d3x_cc04h;                     // D3 holds a miss
  assign d3x_cc04h = d3v_q_cc04h && d3m_q_cc04h;
  logic hl_cc04h, mpl_cc04h, mwt_cc04h, rpl_cc04h, rwa_cc04h;
  assign hl_cc04h  = d3v_q_cc04h && !d3m_q_cc04h && !d3w_q_cc04h;       // an answered hit leaves
  assign mpl_cc04h = d3x_cc04h && d3p_q_cc04h && ov_cc04h && !owait_cc04h;  // placed
  assign mwt_cc04h = d3x_cc04h && (!d3p_q_cc04h || (ov_cc04h && owait_cc04h));  // waits
  assign rpl_cc04h = rg2_q_cc04h && ov_cc04h && !owait_cc04h;            // the retry placed
  assign rwa_cc04h = rg2_q_cc04h && ov_cc04h && owait_cc04h;             // waits again
  assign plc_cc04h = mpl_cc04h || rpl_cc04h;

  // The owed entry credits and the answer's valid, under one gate (TI-637:
  // at the 3-bit fold the module's 2% no longer holds them). Every change
  // needs one of these flops set: a credit comes only with gq_q, wn_q (its
  // hit), d3p_q with d3v_q (a placed miss; d3p_q alone holds between
  // lookups) or rg2_q (a placed retry); the count and er_q fall only while
  // one is set; av_q rises only with oq_q or wn_q and falls only while it
  // is set. The enable is from flops alone (CG-5).
  logic [WQ+1:0] ow_nx_cc04h;
  logic          er_nx_cc04h, av_nx_cc04h;
  assign ow_nx_cc04h = e1l_cc04h ? owb_cc04h : owb_cc04h - (WQ+2)'(owb_cc04h != '0);
  assign er_nx_cc04h = e1l_cc04h || owb_cc04h != '0;
  assign av_nx_cc04h = oq_q_cc04h || (wn_q_cc04h && hit_cc04h && !mpr_cc04h && !dst_cc04h);
  logic ow_en_cc04h;
  assign ow_en_cc04h = rst_r01h || |ow_q_cc04h || er_q_cc04h || gq_q_cc04h ||
                     wn_q_cc04h || (d3v_q_cc04h && d3p_q_cc04h) || rg2_q_cc04h ||
                     oq_q_cc04h || avz_q_cc04h || v_cc03h || sal_q_cc04h || sav_q_cc04h || hl_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (ow_en_cc04h) begin
      if (rst_r01h) begin
        ow_q_cc04h <= '0;
        er_q_cc04h <= 1'b0;
        av_q_cc04h <= 1'b0;
        avz_q_cc04h <= 1'b0;
        pavq_q_cc04h <= 1'b0;
        sal_q_cc04h <= 1'b0;
        sav_q_cc04h <= 1'b0;
        sal_p_q_cc04h <= 1'b0;
        sav_p_q_cc04h <= 1'b0;
        hl_q_cc04h <= 1'b0;
      end else begin
        sal_q_cc04h <= st_cc03h;
        sal_p_q_cc04h <= st_cc03h;
        hl_q_cc04h <= gn_q_cc04h && lbk_q_cc04h && v_cc03h && !drop_q_cc03h && !st_cc03h;
        sav_q_cc04h <= lq_q_cc04h && kd2_q_cc04h && hit_cc04h;
        sav_p_q_cc04h <= lq_q_cc04h && kd2_q_cc04h && hit_cc04h;
        ow_q_cc04h <= ow_nx_cc04h;
        er_q_cc04h <= er_nx_cc04h;
        av_q_cc04h <= av_nx_cc04h;
        avz_q_cc04h <= av_nx_cc04h;
        // (a park re-read raises no av for the park: it never makes an entry)
        pavq_q_cc04h <= av_nx_cc04h && !(oq_q_cc04h && op_q_cc04h);
      end
    end
  end
  // dcu_bord's live bookings, flopped (DI-190 (C), MA rev 516): every
  // booking is seen first by the G + 2 term (sg2v), so these enables are
  // this module's own flops. A booking's set changes only when it is made,
  // in sg2v's cycle, so the sets load then alone (bks_en; the live bits'
  // gate, open while any is live, changed on 42% of its cycles with the sets
  // in it, CG-3); the live bits, 2 flops, follow every cycle one is live.
  logic bk_en_cc04h, bks_en_cc04h;
  assign bk_en_cc04h  = rst_r01h || sg2v_q_cc04h || |bklq_q_cc04h;
  assign bks_en_cc04h = rst_r01h || sg2v_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (bk_en_cc04h)
      bklq_q_cc04h <= rst_r01h ? 2'b00 : bkl_cc04h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (bks_en_cc04h)
      bksq_q_cc04h <= bks_cc04h;
  end
  // The flopped view never under-blocks: each booking dcu_bord holds live
  // now is in the G + 2 term or the flopped bookings.
  logic [1:0] bkseen_cc04h;
  always_comb begin
    for (int k = 0; k < 2; k++)
      bkseen_cc04h[k] = !bkl_cc04h[k] ||
                        (!NOG2 && sg2v_q_cc04h && sg2s_q_cc04h == bks_cc04h[k*WR +: WR]) ||
                        (bklq_q_cc04h[0] && bksq_q_cc04h[0 +: WR] == bks_cc04h[k*WR +: WR]) ||
                        (bklq_q_cc04h[1] && bksq_q_cc04h[WR +: WR] == bks_cc04h[k*WR +: WR]);
  end
  `CCV_ASSERT(bctl_book_seen, &bkseen_cc04h)
  // The booking's warnings from this module's own flops (CG-5), for the
  // queue's pop gate: dcu_bord's bh is the store read GAP - 2 cycles after
  // its access (sgd's last bit) and its bw a cycle after bh (bhq).
  `CCV_ASSERT(bctl_bh_own, rst_r01h || bh_cc04h == sgd_q_cc04h[GAP-5])
  `CCV_ASSERT(bctl_bw_own, rst_r01h || bw_cc04h == bhq_q_cc04h)
  // The store ack's req_id and slot, the D2 store's (its own slot).
  logic sk_en_cc04h;
  assign sk_en_cc04h = lq_q_cc04h && kd2_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (sk_en_cc04h) begin
      srid_q_cc04h  <= rid_q_cc04h;
      sslot_q_cc04h <= slot_q_cc04h;
    end
  end
  // The gate's enable covers every change of its flops.
  // The answer's leads are copies of what the answer reads (DI-149): a
  // waiter's or re-read's answer and a lookup's are never due together
  // (one access a cycle), and an answer on its own slot is a lookup's.
  `CCV_ASSERT(bctl_answer_one, !(oq_q_cc04h && wn_q_cc04h))
  `CCV_ASSERT(bctl_answer_lead, avl_q_cc04h == (oq_q_cc04h || wn_q_cc04h) &&
              aown_q_cc04h == wn_q_cc04h && (!wn_q_cc04h || aoslot_q_cc04h == slot_q_cc04h))
  `CCV_ASSERT(bctl_ow_gated, ow_en_cc04h || (ow_nx_cc04h == ow_q_cc04h &&
              er_nx_cc04h == er_q_cc04h && av_nx_cc04h == avz_q_cc04h))
  logic [1:0] cz_cc04h;                // a new waiter's cause
  assign cz_cc04h = d3p_q_cc04h ? owhy_cc04h : 2'd3;

  // The entries' state: one clock gate, enabled by an allocation, a D3
  // record or a retry's outcome.
  logic st_en_cc04h;
  assign st_en_cc04h = rst_r01h || v_cc03h || d3v_q_cc04h || rg2_q_cc04h || gq_q_cc04h || x4_q_cc04h;
  logic [QD-1:0]   evn_cc04h, mwn_cc04h;
  logic [2*QD-1:0] mcn_cc04h;
  always_comb begin
    for (int e = 0; e < QD; e++) begin
      logic al, fr, mk, mx, rh;
      al = v_cc03h && fe_q_cc04h[e];
      rh = hix_q_cc04h == WQ'(e);
      // a waiter leaves at its access (gq), its entry with it
      fr = (d3e_q_cc04h == WQ'(e) && (hl_cc04h || mpl_cc04h)) || (rpl_cc04h && rh) ||
           (gq_q_cc04h && gae_q_cc04h == WQ'(e));
      mk = d3e_q_cc04h == WQ'(e) && mwt_cc04h;
      mx = x4m_cc04h && xe_q_cc04h == WQ'(e);   // a relook's miss: a late miss (MA rev 222)
      evn_cc04h[e] = rst_r01h ? 1'b0 : al ? !drop_q_cc03h : fr ? 1'b0 : ev_q_cc04h[e];
      mwn_cc04h[e] = rst_r01h ? 1'b0 : (al || fr) ? 1'b0 : (mk || mx) ? 1'b1 : mw_q_cc04h[e];
      mcn_cc04h[2*e +: 2] = mk ? cz_cc04h : mx ? 2'd3 :
                            (rwa_cc04h && rh) ? owhy_cc04h : mc_q_cc04h[2*e +: 2];
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (st_en_cc04h) begin
      ev_q_cc04h  <= evn_cc04h;
      mw_q_cc04h  <= mwn_cc04h;
      mc_q_cc04h  <= mcn_cc04h;
      fe_q_cc04h  <= lowq(~evn_cc04h);
      mh_q_cc04h  <= rst_r01h ? '0 : mh_q_cc04h + WQ'(pop_m_cc04h);
      mh1_q_cc04h <= rst_r01h ? WQ'(1) : mh1_q_cc04h + WQ'(pop_m_cc04h);
      mh1o_q_cc04h <= rst_r01h ? QD'(2) : (mh1o_q_cc04h << pop_m_cc04h) | (mh1o_q_cc04h >> (QD - 32'(pop_m_cc04h)));
      mt_q_cc04h  <= rst_r01h ? '0 : mt_q_cc04h + WQ'(push_m_cc04h);
      mn_q_cc04h  <= rst_r01h ? '0 : mnn_cc04h;
      pwi_q_cc04h <= pix_cc04h;
    end
  end

  logic bwd_cc04h;                     // the D2 lookup now held back missed
  assign bwd_cc04h = (wn_q_cc04h || lq_q_cc04h) && !dv_q_cc04h && !hit_cc04h;
  logic dvn_cc04h;
  assign dvn_cc04h = v_cc03h && !drop_q_cc03h && !(|mwn_cc04h) && !bwd_cc04h;
  logic d3_en_cc04h;
  assign d3_en_cc04h = wn_q_cc04h || lq_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      dv_q_cc04h  <= 1'b0;
      dvo_q_cc04h <= 1'b0;
      rg1_q_cc04h <= 1'b0;
      rov_q_cc04h <= 1'b0;
    end else begin
      dv_q_cc04h  <= dvn_cc04h;
      dvo_q_cc04h <= dvn_cc04h;
      rg1_q_cc04h <= gnt_cc04h;
      rov_q_cc04h <= mnn_cc04h != '0 && !gnt_cc04h && !rg1_q_cc04h;
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (d3_en_cc04h) begin
      d3m_q_cc04h <= !hit_cc04h;
      d3p_q_cc04h <= dv_q_cc04h;
      d3e_q_cc04h <= ei_q_cc04h;
      d3w_q_cc04h <= (lq_q_cc04h && hit_cc04h) || wst_cc04h;
    end
  end

  // The miss-wait FIFO: a waiter is pushed at its D3; the head pops when its
  // retry is placed. The pointers and the count are in the entries' clock
  // gate (above), and so is the last D3's entry (pwi, read only the cycle
  // after). The index is written a cycle on, under the bank's flop of the
  // push (CG-5: the push is dcu_mshr's outcome), into the slot behind the
  // tail, through a mask (one gate), and only if it changes the slot (the
  // compare made at the push): a pop reads around it.
  assign pix_cc04h = x4m_cc04h ? xe_q_cc04h : d3e_q_cc04h;
  assign push_m_cc04h = mwt_cc04h || x4m_cc04h;
  assign pop_m_cc04h  = rpl_cc04h;
  assign mnn_cc04h = mn_q_cc04h + (WQ+1)'(push_m_cc04h) - (WQ+1)'(pop_m_cc04h);
  logic pw_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) pw_q_cc04h <= 1'b0;
    else          pw_q_cc04h <= push_m_cc04h && pix_cc04h != mq_q_cc04h[mt_q_cc04h*WQ +: WQ];
  end
  logic [WQ-1:0] mtw_cc04h;
  assign mtw_cc04h = mt_q_cc04h - 1'b1;
  logic mqw_en_cc04h;
  assign mqw_en_cc04h = pw_q_cc04h;
  logic [WQ*QD-1:0] mqm_cc04h;
  always_comb begin
    for (int e = 0; e < QD; e++)
      mqm_cc04h[e*WQ +: WQ] = {WQ{mtw_cc04h == WQ'(e)}};
  end
  always_ff @(posedge dcu_core_clk) begin
    if (mqw_en_cc04h)
      mq_q_cc04h <= (mq_q_cc04h & ~mqm_cc04h) | ({QD{pwi_q_cc04h}} & mqm_cc04h);
  end

  // The next head (after this cycle's push and pop): the one behind a popped
  // head (the entry written now, when it is the second: mt, mh and mn move
  // together, so mt - 1 = mh + 1 just when mn = 2), or a waiter pushed into
  // an empty FIFO; its payload is loaded and
  // stamped, from flops (CG-5), at a retry's outcome (a wait again restamps
  // the same head) or at a D3 miss into an empty FIFO.
  logic [WQ-1:0] mh1_cc04h;
  assign mh1_cc04h = mh1_q_cc04h;
  logic [WQ-1:0] nh_cc04h;
  logic [WQ-1:0] mqh1_cc04h;          // mq[mh1], through mh1's one-hot copy
  always_comb begin
    mqh1_cc04h = '0;
    for (int k = 0; k < QD; k++) mqh1_cc04h = mqh1_cc04h | ({WQ{mh1o_q_cc04h[k]}} & mq_q_cc04h[k*WQ +: WQ]);
  end
  always_comb begin
    if (pop_m_cc04h) nh_cc04h = mn_q_cc04h < (WQ+1)'(2) ? pix_cc04h :
                                pw_q_cc04h && mn_q_cc04h == (WQ+1)'(2) ? pwi_q_cc04h :
                                mqh1_cc04h;
    else             nh_cc04h = mn_q_cc04h == '0 ? pix_cc04h : hix_q_cc04h;
  end
  logic hd_en_cc04h;
  assign hd_en_cc04h = rg2_q_cc04h || ((d3x_cc04h || x4m_cc04h) && mn_q_cc04h == '0);
  logic [QD-1:0] nho_cc04h;
  always_comb begin
    for (int e = 0; e < QD; e++) nho_cc04h[e] = nh_cc04h == WQ'(e);
  end
  logic [WL-1:0] npa_cc04h;
  logic [WI-1:0] nrid_cc04h;
  logic [1:0]    nop_cc04h;
  logic          nexc_cc04h;
  logic [WF-1:0] nfld_cc04h;
  logic [WST-1:0] nsti_cc04h;
  always_comb begin
    npa_cc04h = '0; nrid_cc04h = '0; nop_cc04h = '0; nexc_cc04h = 1'b0; nfld_cc04h = '0; nsti_cc04h = '0;
    for (int e = 0; e < QD; e++)
      if (nho_cc04h[e]) begin
        npa_cc04h  = npa_cc04h  | epa_q_cc04h[e];
        nrid_cc04h = nrid_cc04h | erid_q_cc04h[e];
        nop_cc04h  = nop_cc04h  | eop_q_cc04h[e];
        nexc_cc04h = nexc_cc04h | eexc_q_cc04h[e];
        nfld_cc04h = nfld_cc04h | efld_q_cc04h[e];
        nsti_cc04h = nsti_cc04h | esti_q_cc04h[e];
      end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (hd_en_cc04h) begin
      hix_q_cc04h   <= nh_cc04h;
      hst_q_cc04h   <= ts_q_cc04h;
      ypa_q_cc04h   <= npa_cc04h;
      yrid_q_cc04h  <= nrid_cc04h;
      yop_q_cc04h   <= nop_cc04h;
      yexc_q_cc04h <= nexc_cc04h;
      yfld_q_cc04h <= nfld_cc04h;
      ysti_q_cc04h <= nsti_cc04h;
    end
  end

  // The PLRU bits: per set, a tree of WAYS-1, a touch pointing every node on
  // the way's path away from it (the model's plruTouch). Two sets a clock
  // gate (a set's 7 alone are under the gate's 8).
  logic [NPL-1:0] pl_q_cc04h [NSET];
  // A touch's nodes (the mask) and their new values: the set's bits are
  // written back through the mask, an AND-OR, so the pair of sets stays one
  // gate (a per-bit hold would split it).
  function automatic logic [2*NPL-1:0] path(input logic [WWY-1:0] way);
    logic [NPL-1:0] m, v;
    int n, lo, half;
    logic right;
    m = '0; v = '0; n = 0; lo = 0;
    for (half = WAYS / 2; half > 0; half = half / 2) begin
      right = {{(32-WWY){1'b0}}, way} >= lo + half;
      m[n] = 1'b1;
      v[n] = !right;
      if (right) lo = lo + half;
      n = 2 * n + 1 + (right ? 1 : 0);
    end
    path = {m, v};
  endfunction
  for (genvar p = 0; p < NSET / 2; p++) begin : g_pl
    logic                 pl_en_cc04h;
    logic [2*NPL-1:0]     pln_cc04h;
    assign pl_en_cc04h = rst_r01h || (pu_q_cc04h && pus_q_cc04h[WR-1:1] == (WR-1)'(p)) ||
                         (fu_q_cc04h && fus_q_cc04h[WR-1:1] == (WR-1)'(p));
    // A hit's touch, then a fill's (its victim made most recently used), so
    // a fill's wins where both touch one set.
    always_comb begin
      for (int h = 0; h < 2; h++) begin
        logic [NPL-1:0] m, v, m2, v2, x;
        {m, v}   = path(puw_q_cc04h);
        {m2, v2} = path(fuw_q_cc04h);
        m  = rst_r01h ? '1 : pu_q_cc04h && pus_q_cc04h == WR'(2*p+h) ? m : '0;
        v  = rst_r01h ? '0 : v;
        m2 = !rst_r01h && fu_q_cc04h && fus_q_cc04h == WR'(2*p+h) ? m2 : '0;
        x  = (pl_q_cc04h[2*p+h] & ~m) | (v & m);
        pln_cc04h[h*NPL +: NPL] = (x & ~m2) | (v2 & m2);
      end
    end
    always_ff @(posedge dcu_core_clk) begin
      if (pl_en_cc04h) begin
        pl_q_cc04h[2*p]   <= pln_cc04h[0 +: NPL];
        pl_q_cc04h[2*p+1] <= pln_cc04h[NPL +: NPL];
      end
    end
  end
  logic pu_en_cc04h;
  assign pu_en_cc04h = (wn_q_cc04h || lq_q_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (pu_en_cc04h) begin
      pus_q_cc04h <= set_q_cc04h;
      puw_q_cc04h <= hw_cc04h;
    end
  end

  // A set's PLRU victim (the model's plruVictim).
  function automatic logic [WWY-1:0] victim(input logic [NPL-1:0] b);
    int n, lo, half;
    logic right;
    n = 0; lo = 0;
    for (half = WAYS / 2; half > 0; half = half / 2) begin
      right = b[n];
      if (right) lo = lo + half;
      n = 2 * n + 1 + (right ? 1 : 0);
    end
    victim = WWY'(lo);
  endfunction

  // ---- slice 2 part 1: the fill's victim and write (DI-39, DI-37) -----------
  // F+1  the lead: dcu_mshr's valid, for this bank, flopped (a lead, CG-5).
  // F+2  the payload on the wires (dcu_mshr's set and fold, dcu_fill's
  //      buffer) goes into a free write slot, chosen a cycle ahead, and the
  //      state the victim is chosen from is captured: the set's fold-table
  //      valid bits (a way's valid), its PLRU bits and the ways the bank's
  //      other fills reserve.
  // F+3  the victim, from those flops (so it is F+2's choice): the lowest
  //      invalid way, else the PLRU victim, else the lowest way not reserved
  //      (none is: a bank holds at most NFB fills and a set has WAYS ways).
  //      The slot takes it (until then a bypass stands in for the slot's
  //      way: the next fill's reservations, a grant now), and a cycle on, at
  //      F+4 from flops, the PLRU marks it most recently used (seen from
  //      F+5). The write is a waiter from F+3: granted for
  //      F+4 on after the lookups' waiters, or, once its access would be at
  //      F+4+K or later, held (DI-37): ahead of all but the mispredict
  //      re-read.
  // W    the SRAM writes the buffer's line at {set, way} (wdv, wdb), and the
  //      fold table takes the way's fold and valid; the slot frees.
  // The tag RF's write (DI-25's read-modify-write) is dcu_btag's, and
  // tag-stale marking, the next increment's.
  logic fl_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    fl_q_cc04h <= !rst_r01h && flv_cc03h && |(fbk_cc03h & bkoh_cr00h);
  end
  logic [WR-1:0] fs_cc03h;
  assign fs_cc03h = fwset_cc03h;
  // The write slots: valid, set, way, fold, buffer, the pick's time, held.
  // A ring: a payload takes the tail, a grant frees the head. A slot is held
  // once it is KH old, and holding is sticky, so an older slot is held no
  // later than a younger one; the oldest held slot, else the oldest slot, is
  // always the head, and slots free in the order they were taken.
  logic [NFW-1:0]  hd_q_cc04h, fsel_q_cc04h;
  (* keep *) logic [NFW-1:0] sv_q_cc04h;    // sv and mc's copy, each kept,
  (* keep *) logic [NFW-1:0] svm_q_cc04h;   // or synthesis merges them (NGD-7)
  (* keep *) logic fhqo_q_cc04h;            // fhq's flop for the port to rarb (NGD-7)
  (* keep *) logic [NFW-1:0] hp_q_cc04h;
  logic [WR-1:0]   ss_q_cc04h [NFW];
  logic [WWY-1:0]  sw_q_cc04h [NFW];
  logic [WF-1:0]   sf_q_cc04h [NFW];
  logic [WFB-1:0]  sb_q_cc04h [NFW];
  logic [WTS-1:0]  st_q_cc04h [NFW];
  logic [NSP-1:0]  sp_q_cc04h [NFW];   // the set, predecoded
  // F+2's payload, flopped; at F+3 the slot takes it (set, fold, buffer,
  // stamp), and its way when its snapshot was taken at F+2.
  (* keep *) logic fl2_q_cc04h;
  (* keep *) logic fl2p_q_cc04h;      // fl2 again, for the reservations' set compares (NGD-1)
  (* keep *) logic [NFW-1:0] fl2s_q_cc04h;   // fl2 again, a copy per slot for sn (NGD-1: fl2 drove 244 loads)
  logic [NFW-1:0]  nsl_q_cc04h;        // the slot F+2 took
  logic [WR-1:0]   fsn_q_cc04h;        // its set
  logic [WF-1:0]   ffd_q_cc04h;        // its fold
  logic [WEB-1:0]  fen_q_cc04h;        // its miss entry (the EvictR's, DI-256)
  logic [WEB-1:0]  se_q_cc04h [NFW];   // each slot's
  logic [WEB-1:0]  vnt_cc04h;          // the head's
  logic            ffp_q_cc04h;        // a prefetch's (DI-232)
  logic [NFW-1:0]  spf_q_cc04h;        // each slot's: a prefetch's
  logic [NFW-1:0]  spfe_cc04h;
  logic [WFB-1:0]  ffb_q_cc04h;        // its buffer
  logic [NSP-1:0]  fsp_q_cc04h;        // its set, predecoded
  // The victim's snapshot (DI-43, MA rev 184): one a cycle, of a set outside
  // the fold table's margin (the fill's fold write this cycle or last):
  // the oldest slot still without a way, else the new payload. A slot
  // without a way (pw) reserves none and is no waiter; it sees the others'
  // reservations when its snapshot is taken.
  logic [NFW-1:0]  fpw_q_cc04h;         // a slot still without a way
  (* keep *) logic vt_q_cc04h;         // a snapshot taken last cycle
  (* keep *) logic vtm_q_cc04h;        // vt and hv again, for mc's own cone (NGD-7)
  (* keep *) logic hvm_q_cc04h;
  (* keep *) logic vtd_q_cc04h;        // and again for the grant's cone (ch, NGD-1) and the no-park window's compares
  (* keep *) logic hvd_q_cc04h;
  logic            vvl_cc04h;          // the snapshot's victim is a valid line (DI-256): no way
                                       // both invalid and unreserved, from the snapshot's flops
  logic [NFW-1:0]  dpd_q_cc04h, sd_q_cc04h;   // (the EvictR's: below)
  logic [NFW-1:0]  snt_q_cc04h;        // the slot F+2 took, its payload without one
  (* keep *) logic [NFW-1:0] tsl_q_cc04h;      // for this slot
  (* keep *) logic [NFW-1:0] tslm_q_cc04h;   // its copy for mc's cone (NGD-7)
  logic [WR-1:0]   sns_q_cc04h;        // of this set
  logic [WAYS-1:0] fvr_q_cc04h, rsv_q_cc04h;
  logic [NPL-1:0]  plr_q_cc04h;
  logic [WAYS-1:0] inv_cc04h;
  logic [WWY-1:0]  pvw_cc04h, vw_cc04h;
  // A pinned way (dcu_park's answer for the snapshot's set) is skipped as
  // a reserved one is; with every way reserved or pinned the slot finds no
  // victim and stays without a way, for a later snapshot (MA rev 408: the
  // fill waits for the re-read).
  logic [WAYS-1:0] rsp_cc04h;
  logic            hv_cc04h;           // a victim found
  (* keep *) logic hv_q_cc04h;         // (the snapshot's: some way neither reserved nor pinned)
  assign rsp_cc04h = rsv_q_cc04h;      // (the pins taken in at the snapshot)
  assign hv_cc04h  = hv_q_cc04h;
  assign inv_cc04h = ~fvr_q_cc04h & ~rsp_cc04h;
  assign vvl_cc04h = !(|inv_cc04h);
  assign pvw_cc04h = victim(plr_q_cc04h);
  assign vw_cc04h  = |inv_cc04h ? enc(lowest(inv_cc04h)) :
                     !rsp_cc04h[pvw_cc04h] ? pvw_cc04h : enc(lowest(~rsp_cc04h));
  logic [WAYS-1:0] vwo_cc04h;          // the same, one-hot (the reservations')
  assign vwo_cc04h = |inv_cc04h ? lowest(inv_cc04h) :
                     !rsp_cc04h[pvw_cc04h] ? WAYS'(1) << pvw_cc04h : lowest(~rsp_cc04h);
  // Each slot's fields as they stand this cycle, with those written now (the
  // bypass: the reservations, a grant now). An AND-OR, so that synthesis
  // keeps it apart from the slot flops' own enable mux.
  logic [NFW-1:0]  sn_cc04h, vn_cc04h, fhw_cc04h;
  logic [WR-1:0]   sse_cc04h [NFW];
  logic [WWY-1:0]  swe_cc04h [NFW];
  logic [WF-1:0]   sfe_cc04h [NFW];
  logic [WFB-1:0]  sbe_cc04h [NFW];
  logic [NSP-1:0]  spe_cc04h [NFW];
  assign sn_cc04h = nsl_q_cc04h & fl2s_q_cc04h;   // the payload's slot
  assign vn_cc04h = tsl_q_cc04h & {NFW{vt_q_cc04h && hv_cc04h}};   // the way's
  logic [NFW-1:0] vtn_cc04h;           // the slot picking its victim now
  assign vtn_cc04h = tsl_q_cc04h & {NFW{vt_q_cc04h}};
  // it has its way (if valid): its victim's way now, or no way owed (hw0_q:
  // ~fpw & ~sn, formed a cycle ahead, so the head's write check, the bank's
  // free bit and the waiter's grant (mc_cc04h's cone and the hit FIFO's
  // pointers) start at one flop, not at nsl, fl2 and fpw; NGD-1, NGD-7).
  // It changes only when a fill lands (F+1, fl_q: its slot owes a way next
  // cycle) or a victim is found (vn), from flops (CG-5). hw0, pnv (below)
  // and fpw share one gate (CG-4): each is written its exact next value
  // whenever any may change (hw0_nx is ~fpw & ~sn a cycle on, and pnv's and
  // fpw's terms, sn and vn, are all zero outside fl2 and vt), so none holds
  // inside it.
  logic [NFW-1:0] hw0_q_cc04h, hw0_nx_cc04h;
  logic [NFW-1:0] pnv_q_cc04h;   // (a slot whose set was pinned out: below)
  logic [NFW-1:0] ssq_q_cc04h, ssn_cc04h;   // (each slot's set against the lead's: below)
  logic [NFW-1:0] nw_cc04h;      // (the slot this cycle's payload fills)
  assign hw0_nx_cc04h = ~((fpw_q_cc04h | sn_cc04h) & ~vn_cc04h) & ~(fsel_q_cc04h & {NFW{fl_q_cc04h}});
  logic hwp_en_cc04h;
  // (and ssq, which a slot that still owes a way needs fresh: fpw)
  assign hwp_en_cc04h = rst_r01h || fl_q_cc04h || vt_q_cc04h || fl2_q_cc04h || |fpw_q_cc04h;
  always_ff @(posedge dcu_core_clk)
    if (hwp_en_cc04h) begin
      hw0_q_cc04h <= rst_r01h ? '1 : hw0_nx_cc04h;
      pnv_q_cc04h <= rst_r01h ? '0 : (pnv_q_cc04h & ~sn_cc04h & ~vn_cc04h) | (tsl_q_cc04h & {NFW{vt_q_cc04h && !hv_cc04h}});
      fpw_q_cc04h <= rst_r01h ? '0 : (fpw_q_cc04h | sn_cc04h) & ~vn_cc04h;
      ssq_q_cc04h <= rst_r01h ? '0 : ssn_cc04h;
    end
  `CCV_ASSERT(bctl_hw0_copy, rst_r01h || hw0_q_cc04h == (~fpw_q_cc04h & ~sn_cc04h))
  assign fhw_cc04h = vn_cc04h | hw0_q_cc04h;
  always_comb begin
    for (int f = 0; f < NFW; f++) begin
      sse_cc04h[f] = (fsn_q_cc04h & {WR{sn_cc04h[f]}})  | (ss_q_cc04h[f] & {WR{!sn_cc04h[f]}});
      swe_cc04h[f] = (vw_cc04h    & {WWY{vn_cc04h[f]}}) | (sw_q_cc04h[f] & {WWY{!vn_cc04h[f]}});
      sfe_cc04h[f] = (ffd_q_cc04h & {WF{sn_cc04h[f]}})  | (sf_q_cc04h[f] & {WF{!sn_cc04h[f]}});
      spfe_cc04h[f] = sn_cc04h[f] ? ffp_q_cc04h : spf_q_cc04h[f];
      sbe_cc04h[f] = (ffb_q_cc04h & {WFB{sn_cc04h[f]}}) | (sb_q_cc04h[f] & {WFB{!sn_cc04h[f]}});
      spe_cc04h[f] = (fsp_q_cc04h & {NSP{sn_cc04h[f]}}) | (sp_q_cc04h[f] & {NSP{!sn_cc04h[f]}});
    end
  end
  // Which snapshot: each waiting slot's set against the margin, the oldest
  // (the ring from its head) that is outside it, else the new payload's.
  logic [NFW-1:0]  pe_cc04h, ps_cc04h, hpm_cc04h, hpr_cc04h;
  logic [NFW-1:0]  old_cc04h [NFW];
  (* keep *) logic [NFW-1:0] hpo_q_cc04h;   // the head, a copy for the pick's order
  (* keep *) logic [NFW-1:0] hpr_q_cc04h;   // and one for the head's row compare (chg)
  logic            mgn_cc04h;
  // The payload's, a cycle ahead (F+2, from its set on the wires): mwn, its
  // set is the next write's (the one captured now, else the one held);
  // mgn1, this cycle's write is to its set.
  logic            mwn_q_cc04h, mgn1_q_cc04h;
  logic [NSP-1:0]  fsd_cc03h;          // the payload's set, predecoded
  logic [NSP-1:0]  hsp_cc04h;           // the head's set, predecoded
  always_comb begin
    hsp_cc04h = '0;
    for (int f = 0; f < NFW; f++) hsp_cc04h = hsp_cc04h | (spe_cc04h[f] & {NSP{hp_q_cc04h[f]}});
  end
  logic mwn_en_cc04h;
  assign mwn_en_cc04h = fl_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (mwn_en_cc04h) begin
      mwn_q_cc04h  <= wf_en_cc04h ? psame(hsp_cc04h, fsd_cc03h) : psame(wsp_q_cc04h, fsd_cc03h);
      mgn1_q_cc04h <= ftfe_cc04h && psame(wsp_q_cc04h, fsd_cc03h);
    end
  end
  logic [NFW-1:0]  mwq_q_cc04h;
  always_comb begin
    for (int f = 0; f < NFW; f++) mgpn_cc04h[f] = ftfe_cc04h && psame(wsp_q_cc04h, spe_cc04h[f]);
  end
  always_comb begin
    // (a waiting slot's margin from flops, a cycle ahead: mwq, its set is
    // the write's, captured with the write's fields; mgp, last cycle's write
    // was to its set. The payload F+3 writes, which F+2 found in the margin:
    // one compare, from F+2's set.)
    mgn_cc04h = (ftfe_cc04h && mwn_q_cc04h) || mgn1_q_cc04h;
    for (int f = 0; f < NFW; f++)
      pe_cc04h[f] = (sv_q_cc04h[f] && fpw_q_cc04h[f] &&
                     !((ftfe_cc04h && mwq_q_cc04h[f]) || mgp_q_cc04h[f])) ||
                    (snt_q_cc04h[f] && !mgn_cc04h);   // (valid, and no way yet)
    // The checked candidate alone, and never the slot picking its victim
    // now (named again while its snapshot was in flight; from flops).
    pe_cc04h = pe_cc04h & vs2_q_cc04h & ~vtn_cc04h;
    // (the ring's order from the head, from its flop alone: t is older
    // than f when t is at or past the head and f is not, or both are on
    // one side and t comes first)
    // (the head rotates a cycle late, at W: rotated here while gfa says so)
    // hpm[f]: the head is at f or before, an OR over the rotated head's
    // bits 0..f (a tree, not a chain)
    hpr_cc04h = gfa_q_cc04h ? {hpo_q_cc04h[NFW-2:0], hpo_q_cc04h[NFW-1]} : hpo_q_cc04h;
    for (int f = 0; f < NFW; f++)
      hpm_cc04h[f] = |(hpr_cc04h & NFW'((2 << f) - 1));
    for (int f = 0; f < NFW; f++)
      for (int t = 0; t < NFW; t++)
        old_cc04h[f][t] = t != f && ((hpm_cc04h[t] && !hpm_cc04h[f]) ||
                                     (hpm_cc04h[t] == hpm_cc04h[f] && t < f));
    for (int f = 0; f < NFW; f++) ps_cc04h[f] = pe_cc04h[f] && !(|(pe_cc04h & old_cc04h[f]));
  end
  // The pin check's candidate (DI-155 (1); DI-157, MA rev 464), chosen
  // two cycles ahead of its snapshot: named now, its set leaves vck's flop
  // next cycle (the check), and dcu_park's answer arrives with the snapshot
  // after, which takes it into the reservations, so the pick and hv are
  // from flops. The candidate is the oldest slot still without a way (one
  // this cycle's snapshot does not take, or the payload that missed its
  // snapshot now); it may be named again the next cycle, so a snapshot it
  // misses (the margin, a lead's check) costs a cycle. A fill's lead takes its cycle's check (dcu_park reads the lead's
  // set from dcu_mshr), so the slot checked then is not snapshotted (vs2):
  // it waits for its next check (the candidate-change rule, MA rev 464).
  logic [NFW-1:0]  vsn_nx_cc04h;
  logic [NFW-1:0]  tsn_cc04h, sntn_cc04h;
  // (the payload's yield to an older waiter of its set, and its hand-off:
  // below, by the take)
  logic [NFW-1:0] pwt_cc04h;           // the slots still waiting for a way
  logic [NFW-1:0] hsw_cc04h, hof_cc04h;
  logic           phd_cc04h;           // the payload held by one of its set
  logic           nmg_cc04h;           // the payload's set in the margin
  logic [WR-1:0]   vck_nx_cc04h;
  logic            fln_cc03h;
  assign fln_cc03h  = flv_cc03h && |(fbk_cc03h & bkoh_cr00h);
  assign tsn_cc04h  = (pa_cc04h ? ps_cc04h : phd_cc04h ? hof_cc04h : fsel_q_cc04h) & {NFW{tk_cc04h}};
  assign sntn_cc04h = fsel_q_cc04h & {NFW{fl_q_cc04h && (pa_cc04h || nm_cc04h)}};
  // A slot whose set was pinned out ranks after every other candidate, so a
  // long pin starves no other set's snapshot: the order is the ring's with
  // pnv above it, both from flops (pnv clears with the victim it finds).
  logic [NFW-1:0]  ocd_cc04h [NFW];
  always_comb
    for (int f = 0; f < NFW; f++)
      for (int t = 0; t < NFW; t++)
        ocd_cc04h[f][t] = t != f && (pnv_q_cc04h[f] ? (!pnv_q_cc04h[t] || old_cc04h[f][t])
                                                    : (!pnv_q_cc04h[t] && old_cc04h[f][t]));
  // (the pick, from the candidates cdn, is below the slots' next state svn)
  // vck is the lead's slice (ungated, a lead: the block's 2%). vs is written
  // every cycle too (4 flops, in the module's 2% allowance, not
  // rtl/cg-waivers.json; its copy a cycle on, vs2r, rides the copies' gate
  // below the exception path): the candidate moves with a payload (F+2, F+3), a
  // snapshot (pa), its victim (vt) and the ring's head (gfa), a gate on those
  // was enabled 1600-3500 cycles a scenario and changed on under 1% of them
  // (CG-3), and the exact change is past CG-2's 8 NGD.
  logic [WR-1:0]   vck_q_cc04h;
  logic [NFW-1:0]  vs_q_cc04h;          // the slot checked now
  logic [NFW-1:0]  vs2r_q_cc04h;        // (vs, a cycle on: vs2 unless a lead took the check)
  logic            fln_q_cc04h;         // (a fill's lead took last cycle's check)
  always_ff @(posedge dcu_core_clk) begin
    vck_q_cc04h  <= vck_nx_cc04h;
    fln_q_cc04h  <= fln_cc03h;
    vs_q_cc04h   <= rst_r01h ? '0 : vsn_nx_cc04h;
  end
  assign vs2_q_cc04h = vs2r_q_cc04h & {NFW{!fln_q_cc04h}};

  // ---- the no-park window (DI-158; MA rev 465 (b)) ----
  // From a set's check (C: vck, or the lead's set when a fill's lead names
  // the bank) to the fill's write, no read on its victim may answer, for it
  // could park and be re-read after W from the new line. The victim is
  // known only at the pick (C + 2), so until then every way of the checked
  // set is in the window: the check (C), the snapshot (C + 1: the payload's
  // set, or the slot checked a cycle back), the pick (C + 2); from C + 3 the
  // slot's own way while it holds it (to its grant; not in the cycle a new
  // payload takes the slot, sn, whose fields are still the last fill's).
  // The RTL's form
  // is a superset of (b)'s: a D2 hit in the window is tag-stale and relooks
  // once, answered in time or not (D2's mst and m2st); a queue head in the
  // window, or a relook whose new way is, is held (hnw), neither granted
  // nor relooked, until the window moves on. The reads past their D2
  // at C are dcu_park's (D3 on: its pins, vpin) or accesses at C - 1 to
  // C + 1, in flight at the snapshot (exm, below: kept out of the pick).
  // The window's sets, predecoded: the lead's and the payload's from the
  // wires (03), the slots' checks and the snapshot's from flops (04).
  logic [NSP-1:0] nlk_cc03h, nfk_cc03h;
  assign nlk_cc03h = pdec(fls_cc03h);
  assign nfk_cc03h = fsd_cc03h;
  logic [NSP-1:0] npk_cc04h [4];
  logic [3:0]     npv_cc04h;
  always_comb begin
    // the checks' sets, the slots' own (predecoded; no flop of vck's: NGD-7,
    // CG-3): vs's, from its slot's flops, or the payload's when that slot
    // takes it now (sn: in the valids alone, off the compares), and vs2's
    npk_cc04h[0] = '0; npk_cc04h[1] = '0;
    for (int f = 0; f < NFW; f++) begin
      npk_cc04h[0] = npk_cc04h[0] | (sp_q_cc04h[f] & {NSP{vs_q_cc04h[f]}});
      npk_cc04h[1] = npk_cc04h[1] | (sp_q_cc04h[f] & {NSP{vs2_q_cc04h[f]}});
    end
    npk_cc04h[3] = fsp_q_cc04h;
    npv_cc04h[0] = |(vs_q_cc04h & ~sn_cc04h);
    npv_cc04h[3] = |(vs_q_cc04h & sn_cc04h);
    npv_cc04h[1] = |vs2_q_cc04h;
    npk_cc04h[2] = pdec(sns_q_cc04h); npv_cc04h[2] = vtd_q_cc04h;
  end
  // np: an address {set, way} in the window. Every queue entry's and the
  // pending push's are compared in parallel, then the head candidates'
  // (qh, qh + 1, qh + 2) bits selected; the relook's {xsi, xw} last.
  function automatic logic npm(input logic [WR+WWY-1:0] a, input logic [NSP-1:0] lk,
                               input logic lv, input logic [NSP-1:0] fk, input logic fv,
                               input logic [4*NSP-1:0] kk, input logic [3:0] kv,
                               input logic [NFW-1:0] sl, input logic [NSP*NFW-1:0] spv,
                               input logic [WWY*NFW-1:0] swv);
    logic [NSP-1:0] d;
    logic           m;
    d = pdec(a[WWY +: WR]);
    m = (lv && psame(lk, d)) || (fv && psame(fk, d));
    for (int j = 0; j < 4; j++) m = m || (kv[j] && psame(kk[j*NSP +: NSP], d));
    for (int f = 0; f < NFW; f++)
      m = m || (sl[f] && psame(spv[f*NSP +: NSP], d) && swv[f*WWY +: WWY] == a[WWY-1:0]);
    npm = NPON && m;
  endfunction
  logic [NFW-1:0]     nsl_cc04h;      // a slot whose way is in the window
  logic [NSP*NFW-1:0] nsp_cc04h;
  logic [WWY*NFW-1:0] nsw_cc04h;
  logic [4*NSP-1:0]   nkk_cc04h;
  always_comb begin
    for (int f = 0; f < NFW; f++) begin
      nsl_cc04h[f] = sv_q_cc04h[f] && !fpw_q_cc04h[f] && !sn_cc04h[f];
      nsp_cc04h[f*NSP +: NSP] = sp_q_cc04h[f];
      nsw_cc04h[f*WWY +: WWY] = sw_q_cc04h[f];
    end
    for (int j = 0; j < 4; j++) nkk_cc04h[j*NSP +: NSP] = npk_cc04h[j];
  end
  logic [QD-1:0] npe_cc04h;           // each entry's
  logic          npp_cc04h;           // the pending push's
  logic [3:0]    npo_cc04h;
  always_comb begin
    for (int e = 0; e < QD; e++)
      npe_cc04h[e] = npm(qa_q_cc04h[e], nlk_cc03h, fln_cc03h, nfk_cc03h, fl_q_cc04h,
                         nkk_cc04h, npv_cc04h, nsl_cc04h, nsp_cc04h, nsw_cc04h);
    npp_cc04h = npm(pa_q_cc04h, nlk_cc03h, fln_cc03h, nfk_cc03h, fl_q_cc04h,
                    nkk_cc04h, npv_cc04h, nsl_cc04h, nsp_cc04h, nsw_cc04h);
    for (int k = 0; k < 3; k++) begin
      logic [WQ-1:0] nqe_cc04h;
      nqe_cc04h = qhs_q_cc04h + WQ'(k);
      npo_cc04h[k] = (pq_q_cc04h && qt_q_cc04h == nqe_cc04h) ? npp_cc04h : npe_cc04h[nqe_cc04h];
    end
    npo_cc04h[3] = npm({xsi_q_cc04h, xw_q_cc04h}, nlk_cc03h, fln_cc03h, nfk_cc03h, fl_q_cc04h,
                       nkk_cc04h, npv_cc04h, nsl_cc04h, nsp_cc04h, nsw_cc04h);
  end
  assign np0_cc04h = npo_cc04h[0];
  assign np1_cc04h = npo_cc04h[1];
  assign np2_cc04h = npo_cc04h[2];
  assign npx_cc04h = npo_cc04h[3];
  // The D2 lookup's: every way of a set in the window, else its slots' ways,
  // taken at its D1 against the window then (npq_q, beside s1k: from flops
  // at D2, where the hit's way meets it in one AND-OR). A set the window
  // takes in the lookup's D2 cycle itself (a check: vck or the lead's) is
  // not in it; that read is in flight at the check's snapshot, so the pick
  // excludes its way (exm, below), and it is not the victim.
  always_comb begin
    logic [NSP-1:0] nd_cc03h;
    logic           nsa_cc04h;
    nd_cc03h  = pdec(setw_q_cc03h);
    nsa_cc04h = (fln_cc03h && psame(nlk_cc03h, nd_cc03h)) || (fl_q_cc04h && psame(nfk_cc03h, nd_cc03h));
    for (int j = 0; j < 4; j++) nsa_cc04h = nsa_cc04h || (npv_cc04h[j] && psame(npk_cc04h[j], nd_cc03h));
    npl_cc04h = {WAYS{nsa_cc04h}};
    for (int f = 0; f < NFW; f++)
      if (sv_q_cc04h[f] && !fpw_q_cc04h[f] && !sn_cc04h[f] && psame(sp_q_cc04h[f], nd_cc03h))
        npl_cc04h = npl_cc04h | (WAYS'(1) << sw_q_cc04h[f]);
    npl_cc04h = npl_cc04h & {WAYS{NPON}};
  end
  // The loser's: its set against the window's sets at its D2 (nsd, above),
  // kept short for the D2 decisions it meets (lh, dst; NGD-1, NGD-3):
  // - the lead's check (an input): a binary compare with the set's own copy
  //   (nsb), not through pdec;
  // - the payload's: flopped at D1 from the lead's set (fwset at F + 2 is
  //   fls at F + 1, the same fill's), with npd's enable (a loser at D2 had
  //   its D1 then);
  // - the snapshot's: binary too; the checks' slots each against npd, from
  //   flops, before their OR (vs and vs2 name one slot each).
  (* keep *) logic [WR-1:0] nsb_q_cc04h;   // the lookup's set at D2, nsd's own copy
  logic                     nfs_q_cc04h;   // the payload at D2 names it (from the lead at D1)
  always_ff @(posedge dcu_core_clk) begin
    if (lc_en_cc03h) begin
      nsb_q_cc04h <= setw_q_cc03h;
      nfs_q_cc04h <= fln_cc03h && fls_cc03h == setw_q_cc03h;
    end
  end
  logic nsdf_cc04h, nsdk_cc04h, nsdn_cc04h;
  always_comb begin
    // (the check's slot against the lookup both ways, the payload's last:
    // fl2 picks between them, so sn's fanout stays off nsd's cone; NGD-1)
    nsdf_cc04h = psame(fsp_q_cc04h, npd_q_cc04h) && |(vs_q_cc04h & nsl_q_cc04h);
    nsdk_cc04h = 1'b0;
    nsdn_cc04h = 1'b0;
    for (int f = 0; f < NFW; f++) begin
      nsdk_cc04h = nsdk_cc04h || (vs_q_cc04h[f] && psame(sp_q_cc04h[f], npd_q_cc04h));
      nsdn_cc04h = nsdn_cc04h || (vs_q_cc04h[f] && !nsl_q_cc04h[f] && psame(sp_q_cc04h[f], npd_q_cc04h));
    end
    for (int f = 0; f < NFW; f++)
      nsdk_cc04h = nsdk_cc04h || (vs2_q_cc04h[f] && psame(sp_q_cc04h[f], npd_q_cc04h));
    for (int f = 0; f < NFW; f++)
      nsdn_cc04h = nsdn_cc04h || (vs2_q_cc04h[f] && psame(sp_q_cc04h[f], npd_q_cc04h));
    nsd_cc04h = (fln_cc03h && fls_cc03h == nsb_q_cc04h) || nfs_q_cc04h ||
                (vtd_q_cc04h && sns_q_cc04h == nsb_q_cc04h) ||
                (fl2_q_cc04h ? nsdf_cc04h || nsdn_cc04h : nsdk_cc04h);
    nsd_cc04h = nsd_cc04h && NPON && !NONSD;
  end
  assign pa_cc04h = |pe_cc04h;
  assign fsd_cc03h = pdec(fs_cc03h);
  // The payload yields to an older waiter of its set (MA rev 566, DI-243):
  // it is not snapshotted while a slot that still needs a way (valid without
  // one, pinned out or not, or last cycle's payload, sn, unless its way is
  // found now: vn) waits on the same set, in its
  // margin or not. It becomes a candidate instead, so a slot only ever waits
  // behind older slots and the snapshot bound holds under same-set traffic.
  // The snapshot the payload's lead paid for (its check is its set's, so
  // the waiter's) goes to the oldest such waiter instead (hof), not the one
  // picking its victim now; else no snapshot is taken this cycle. The
  // snapshot's fields are the payload's set's either way (sset, fvr, plr,
  // rsv), and only the slot it names changes.
  // The set compare is the lead's, a cycle ahead (fwset at F + 2 is fls at
  // F + 1, the same fill's, as nfs's), against each slot's set as it will be
  // then (the slot this cycle's payload fills, nw, takes fs; any other keeps
  // spe), flopped in hwp's gate (ssq): a slot waits at F + 2 only if it owed
  // a way at F + 1 (fpw), or landed then or at F + 2 (fl2, fl), all in the
  // gate's enable, so ssq is fresh wherever pwt names a slot. The hold then
  // reads flops alone (NGD-1, NGD-3: not the payload's set from the input).
  always_comb
    for (int f = 0; f < NFW; f++)
      ssn_cc04h[f] = nw_cc04h[f] ? fs_cc03h == fls_cc03h : psame(spe_cc04h[f], nlk_cc03h);
  assign pwt_cc04h = ((sv_q_cc04h & fpw_q_cc04h) | sn_cc04h) & ~vn_cc04h & ~fsel_q_cc04h;
  logic [NFW-1:0] ssd_cc04h;           // (the assertion's: the payload's own compare)
  always_comb
    for (int f = 0; f < NFW; f++) ssd_cc04h[f] = psame(spe_cc04h[f], fsd_cc03h);
  `CCV_ASSERT(bctl_hold_set, rst_r01h || !fl_q_cc04h || PNH ||
              (pwt_cc04h & ssq_q_cc04h) == (pwt_cc04h & ssd_cc04h))
  always_comb begin
    for (int f = 0; f < NFW; f++)
      hsw_cc04h[f] = pwt_cc04h[f] && ssq_q_cc04h[f] && !PNH;
    phd_cc04h = |hsw_cc04h;
    for (int f = 0; f < NFW; f++)
      hof_cc04h[f] = hsw_cc04h[f] && !vtn_cc04h[f] && !(|(hsw_cc04h & ~vtn_cc04h & old_cc04h[f]));
  end
  assign nmg_cc04h = (ftfe_cc04h && psame(wsp_q_cc04h, fsd_cc03h)) ||
                     (ftp_q_cc04h && psame(ftpp_q_cc04h, fsd_cc03h));
  assign nm_cc04h = nmg_cc04h || phd_cc04h;
  assign tk_cc04h = pa_cc04h || (fl_q_cc04h && !nmg_cc04h && (!phd_cc04h || |hof_cc04h));
  logic [WR-1:0]   sset_cc04h;
  always_comb begin
    sset_cc04h = fs_cc03h & {WR{!pa_cc04h}};
    for (int f = 0; f < NFW; f++)
      sset_cc04h = sset_cc04h | (sse_cc04h[f] & {WR{ps_cc04h[f]}});
  end
  // The snapshot: the set's rows and the reservations (the slots that have
  // their ways, and the write at W, held until the snapshot sees it: MA rev
  // 184's closing of the gap between a grant and its write's visibility).
  logic            rhv_cc04h;
`ifdef CCV_CTL_BCTL_REL_AT_GRANT
  assign rhv_cc04h = 1'b0;             // the control: released at the grant
`else
  assign rhv_cc04h = gfar_q_cc04h;
`endif
  logic [NFW-1:0]  rk_cc04h;           // the slots that reserve
`ifdef CCV_CTL_BCTL_REL_AT_GRANT
  assign rk_cc04h = sv_q_cc04h & fhw_cc04h & ~gf_cc04h;
`else
  assign rk_cc04h = sv_q_cc04h & fhw_cc04h;
`endif
  logic [WAYS-1:0] fvr_cc04h, rsv_cc04h;
  logic [NPL-1:0]  plr_cc04h;
  // Each candidate's row (each slot's, the payload's) is read beside the
  // pick, from its own predecoded set, and then selected by it.
  logic [WAYS-1:0] fvk_cc04h [NFW+1];
  logic [NPL-1:0]  plk_cc04h [NFW+1];
  always_comb begin
    for (int c = 0; c < NFW + 1; c++) begin
      fvk_cc04h[c] = '0;
      plk_cc04h[c] = '0;
      for (int r = 0; r < NSET; r++)
        if (c < NFW ? spe_cc04h[c < NFW ? c : 0][NRL + (r >> WRL)] && spe_cc04h[c < NFW ? c : 0][r & (NRL - 1)]
                    : fsd_cc03h[NRL + (r >> WRL)] && fsd_cc03h[r & (NRL - 1)]) begin
          for (int w = 0; w < WAYS; w++) fvk_cc04h[c][w] = fvk_cc04h[c][w] | ft_q_cc03h[r][w*WFE + WF];
          plk_cc04h[c] = plk_cc04h[c] | pl_q_cc04h[r];
        end
    end
    fvr_cc04h = fvk_cc04h[NFW] & {WAYS{!pa_cc04h}};
    plr_cc04h = plk_cc04h[NFW] & {NPL{!pa_cc04h}};
    for (int f = 0; f < NFW; f++) begin
      fvr_cc04h = fvr_cc04h | (fvk_cc04h[f] & {WAYS{ps_cc04h[f]}});
      plr_cc04h = plr_cc04h | (plk_cc04h[f] & {NPL{ps_cc04h[f]}});
    end
  end
  // The reservations, each candidate's beside the pick (each slot's, the
  // payload's) and then selected by it; the way chosen this cycle (vn's)
  // joins last, by whether its set is the pick's.
  logic [WAYS-1:0] rwo_cc04h [NFW];
  logic [WAYS-1:0] rsc_cc04h [NFW];
  logic [WAYS-1:0] rsn_cc04h, wwo_cc04h;
  logic [NFW-1:0]  vsc_cc04h;
  logic            vsn_cc04h, vsl_cc04h;
  // The slots' sets against each other (and W's), compared from the flops
  // and then selected by sn (the payload's slot takes fsp): spe's compare
  // with sn's select last, off its fanout.
  logic [NFW-1:0]  pss_cc04h [NFW];
  logic [NFW-1:0]  pfs_cc04h;
  logic            pff_cc04h, pwf_cc04h;
  logic [NFW-1:0]  pws_cc04h;
  logic [NFW-1:0]  snp_cc04h;          // sn from fl2's copy
  assign snp_cc04h = nsl_q_cc04h & {NFW{fl2p_q_cc04h}};
  always_comb begin
    pff_cc04h = psame(fsp_q_cc04h, fsp_q_cc04h);
    pwf_cc04h = psame(wsp_q_cc04h, fsp_q_cc04h);
    for (int g = 0; g < NFW; g++) begin
      pfs_cc04h[g] = psame(fsp_q_cc04h, sp_q_cc04h[g]);
      pws_cc04h[g] = psame(wsp_q_cc04h, sp_q_cc04h[g]);
    end
    for (int f = 0; f < NFW; f++)
      for (int g = 0; g < NFW; g++)
        pss_cc04h[f][g] = snp_cc04h[f] ? (snp_cc04h[g] ? pff_cc04h : pfs_cc04h[g]) :
                          snp_cc04h[g] ? pfs_cc04h[f] : psame(sp_q_cc04h[f], sp_q_cc04h[g]);
  end
  always_comb begin
    wwo_cc04h = wfo_q_cc04h;
    for (int f = 0; f < NFW; f++) rwo_cc04h[f] = WAYS'(1) << sw_q_cc04h[f];
    rsn_cc04h = wwo_cc04h & {WAYS{rhv_cc04h && psame(wsp_q_cc04h, fsd_cc03h)}};
    vsn_cc04h = 1'b0;
    for (int f = 0; f < NFW; f++) begin
      if (rk_cc04h[f] && !vn_cc04h[f] && (snp_cc04h[f] ? psame(fsp_q_cc04h, fsd_cc03h) : psame(sp_q_cc04h[f], fsd_cc03h)))
        rsn_cc04h = rsn_cc04h | rwo_cc04h[f];
      vsn_cc04h = vsn_cc04h || (rk_cc04h[f] && vn_cc04h[f] && (snp_cc04h[f] ? psame(fsp_q_cc04h, fsd_cc03h) : psame(sp_q_cc04h[f], fsd_cc03h)));
    end
    for (int g = 0; g < NFW; g++) begin
      rsc_cc04h[g] = wwo_cc04h & {WAYS{rhv_cc04h && (snp_cc04h[g] ? pwf_cc04h : pws_cc04h[g])}};
      vsc_cc04h[g] = 1'b0;
      for (int f = 0; f < NFW; f++) begin
        if (rk_cc04h[f] && !vn_cc04h[f] && pss_cc04h[f][g])
          rsc_cc04h[g] = rsc_cc04h[g] | rwo_cc04h[f];
        vsc_cc04h[g] = vsc_cc04h[g] || (rk_cc04h[f] && vn_cc04h[f] && pss_cc04h[f][g]);
      end
    end
    rsv_cc04h = (rsn_cc04h | exn_cc04h) & {WAYS{!pa_cc04h}};
    for (int g = 0; g < NFW; g++) rsv_cc04h = rsv_cc04h | ((rsc_cc04h[g] | exc_cc04h[g]) & {WAYS{ps_cc04h[g]}});
    vsl_cc04h = (vsn_cc04h && !pa_cc04h) || |(vsc_cc04h & ps_cc04h);
    rsv_cc04h = rsv_cc04h | (vwo_cc04h & {WAYS{vsl_cc04h}});
  end
  // The reads in flight at the snapshot (S = C + 1), out of the pick
  // (DI-158): the last read (an access at S - 1 or S - 2; one every other
  // cycle), held from the SRAM's address (exr), and this cycle's waiter or
  // re-read, from its flops, or the re-read a booking or a held fill keeps
  // waiting (mph; DI-240, MA rev 565): its lookup's D2 was before C (one at
  // C or later is tag-stale), so a held re-read at S or later is held at S,
  // and ra keeps its {set, way} (no lead is granted while it waits). This cycle's new lookup is tag-stale at its D2
  // (the pick's cycle), and dcu_park pins the reads at D3 or later at C.
  // Each candidate's beside the pick, then selected by it, as rsv.
  // (exr is rr_q's twin, kept apart: rr_q drives rrow, NGD-7)
  (* keep *) logic [WR+WWY-1:0] exr_q_cc04h;
  logic              exv1_q_cc04h, exv2_q_cc04h;
  // (rdx: the read, from copies of ce's flops: rd's, and exm's; NGD-7)
  logic rdx_cc04h;
  assign rdx_cc04h = ((gncx_q_cc04h && !dropx_q_cc03h && amx_q_cc04h) || cex_q_cc04h) && !wex_q_cc04h;
  logic exr_en_cc04h;
  assign exr_en_cc04h = rdx_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (exr_en_cc04h) exr_q_cc04h <= sa_cc04h;
  end
  always_ff @(posedge dcu_core_clk) begin
    exv1_q_cc04h <= !rst_r01h && rdx_cc04h;
  end
  // The one-cycle copies of this module's own flops share one gate, open
  // only in a cycle one of them changes (each alone was under no
  // enable, CG-1): vs2r (vs a cycle on), fl2 and its copies fl2p and fl2s (fl), exv2
  // (exv1), rg2 (rg1) and d3v (a D2 lookup held back, wn or lq). Each takes
  // its source every cycle the gate opens, so the exact change is its enable.
  logic cpy_en_cc04h;
  assign cpy_en_cc04h = rst_r01h || |(vs_q_cc04h ^ vs2r_q_cc04h) ||
                        (fl_q_cc04h ^ fl2_q_cc04h) || (exv1_q_cc04h ^ exv2_q_cc04h) ||
                        (rg1_q_cc04h ^ rg2_q_cc04h) || ((wn_q_cc04h || lq_q_cc04h) ^ d3v_q_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (cpy_en_cc04h) begin
      vs2r_q_cc04h <= rst_r01h ? '0 : vs_q_cc04h;
      fl2_q_cc04h  <= !rst_r01h && fl_q_cc04h;
      fl2p_q_cc04h <= !rst_r01h && fl_q_cc04h;
      fl2s_q_cc04h <= {NFW{!rst_r01h && fl_q_cc04h}};
      exv2_q_cc04h <= !rst_r01h && exv1_q_cc04h;
      rg2_q_cc04h  <= !rst_r01h && rg1_q_cc04h;
      d3v_q_cc04h  <= !rst_r01h && (wn_q_cc04h || lq_q_cc04h);
    end
  end
  always_comb begin
    logic [NSP-1:0]    xd1_cc04h, xd0_cc04h;
    logic              xv1_cc04h, xv0_cc04h;
    logic [WAYS-1:0]   xo1_cc04h, xo0_cc04h, xk_cc04h, xf_cc04h;
    xv1_cc04h = NPON && (exv1_q_cc04h || exv2_q_cc04h);
`ifdef CCV_CTL_BCTL_EXM_HELD
    xv0_cc04h = NPON && (gqx_q_cc04h || gr_q_cc04h);   // the control: a held re-read not kept out
`else
    xv0_cc04h = NPON && (gqx_q_cc04h || gr_q_cc04h || mph_q_cc04h);
`endif
    xd1_cc04h = pdec(exr_q_cc04h[WWY +: WR]);
    xd0_cc04h = gqx_q_cc04h ? gaxd_q_cc04h : raxd_q_cc04h;
    xo1_cc04h = WAYS'(1) << exr_q_cc04h[WWY-1:0];
    xo0_cc04h = gqx_q_cc04h ? gaxo_q_cc04h : raxo_q_cc04h;
    exn_cc04h = (xo1_cc04h & {WAYS{xv1_cc04h && psame(xd1_cc04h, fsd_cc03h)}}) |
                (xo0_cc04h & {WAYS{xv0_cc04h && psame(xd0_cc04h, fsd_cc03h)}});
    // (each slot's set and the payload's from their flops, then sn selects:
    // the compares stay out of sn's and spe's cones)
    xf_cc04h = (xo1_cc04h & {WAYS{xv1_cc04h && psame(xd1_cc04h, fsp_q_cc04h)}}) |
               (xo0_cc04h & {WAYS{xv0_cc04h && psame(xd0_cc04h, fsp_q_cc04h)}});
    for (int g = 0; g < NFW; g++) begin
      xk_cc04h = (xo1_cc04h & {WAYS{xv1_cc04h && psame(xd1_cc04h, sp_q_cc04h[g])}}) | (xo0_cc04h & {WAYS{xv0_cc04h && psame(xd0_cc04h, sp_q_cc04h[g])}});
      exc_cc04h[g] = sn_cc04h[g] ? xf_cc04h : xk_cc04h;
    end
  end
  // A held re-read is the only read beside it (no waiter is granted while
  // it waits), so xd0 and xo0 are ra's.
  `CCV_ASSERT(bctl_exm_held, !(mph_q_cc04h && gqx_q_cc04h))
  `CCV_ASSERT(bctl_gax_copy, !gqx_q_cc04h || gaxd_q_cc04h == pdec(ga_q_cc04h[WWY +: WR]) && gaxo_q_cc04h == WAYS'(1) << ga_q_cc04h[WWY-1:0])
  `CCV_ASSERT(bctl_rax_copy, gqx_q_cc04h || !gr_q_cc04h || raxd_q_cc04h == pdec(ra_q_cc04h[WWY +: WR]) && raxo_q_cc04h == WAYS'(1) << ra_q_cc04h[WWY-1:0])
  assign nw_cc04h = fsel_q_cc04h & {NFW{fl_q_cc04h}};
  logic fv_en_cc04h;
  assign fv_en_cc04h = fl_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (fv_en_cc04h) begin
      nsl_q_cc04h <= fsel_q_cc04h;
      fsn_q_cc04h <= fs_cc03h;
      ffd_q_cc04h <= fwfold_cc03h;
      fen_q_cc04h <= fwent_cc03h;
      ffp_q_cc04h <= fwpf_cc03h;
      ffb_q_cc04h <= fwb_cc03h;
      fsp_q_cc04h <= fsd_cc03h;
    end
  end
  // (opened from flops alone, CG-5: whenever a slot or the payload may take
  // the snapshot; vt says whether one did)
  logic tk_en_cc04h;
  assign tk_en_cc04h = fl_q_cc04h ||
                       |((sv_q_cc04h & fpw_q_cc04h & ~vn_cc04h) | snt_q_cc04h);
  always_ff @(posedge dcu_core_clk) begin
    if (tk_en_cc04h) begin
      tsl_q_cc04h <= pa_cc04h ? ps_cc04h : phd_cc04h ? hof_cc04h : fsel_q_cc04h;
      tslm_q_cc04h <= pa_cc04h ? ps_cc04h : phd_cc04h ? hof_cc04h : fsel_q_cc04h;
      sns_q_cc04h <= sset_cc04h;
      fvr_q_cc04h <= fvr_cc04h;
      plr_q_cc04h <= plr_cc04h;
      rsv_q_cc04h <= rsv_cc04h | vpin_cc04h;
      hv_q_cc04h  <= !(&(rsv_cc04h | vpin_cc04h));
      hvm_q_cc04h <= !(&(rsv_cc04h | vpin_cc04h));
      hvd_q_cc04h <= !(&(rsv_cc04h | vpin_cc04h));
    end
  end
  // The slot's fields, one gate a slot: at F+3 the payload's (its stamp
  // F+2's), and its way when its snapshot's victim is known.
  for (genvar f = 0; f < NFW; f++) begin : g_fw
    logic sw_en_cc04h;
    assign sw_en_cc04h = sn_cc04h[f] || vn_cc04h[f];
    always_ff @(posedge dcu_core_clk) begin
      if (sw_en_cc04h) begin
        ss_q_cc04h[f] <= sse_cc04h[f];
        sp_q_cc04h[f] <= spe_cc04h[f];
        sf_q_cc04h[f] <= sfe_cc04h[f];
        spf_q_cc04h[f] <= spfe_cc04h[f];
        sb_q_cc04h[f] <= sbe_cc04h[f];
        sw_q_cc04h[f] <= swe_cc04h[f];
        se_q_cc04h[f] <= sn_cc04h[f] ? fen_q_cc04h : se_q_cc04h[f];
        st_q_cc04h[f] <= sn_cc04h[f] ? ts_q_cc04h[WTS-1:0] - 1'b1 : st_q_cc04h[f];
      end
    end
  end
  // The waiter: the head (the oldest slot; held, if any is), once it has its
  // way.
  logic [NFW-1:0] hc_cc04h, ch_cc04h;
  // A fill's write waits for dcu_btag's port (DI-72): no lead names the
  // bank and no relook asks, the take dcu_btag makes of the grant.
  logic tpf_cc04h;
  // (An EvictR's read at G is an access, so nothing is granted at G and its
  // fill writes at G + 2 at the earliest, dcu_wb's contract; DI-256.)
  assign tpf_cc04h = !xv_q_cc04h && !(|nm_cc01h);
  logic [NFW-1:0] fhwd_cc04h;          // fhw from vt's and hv's grant copies
  // (a valid victim's slot waits for its dirty bit, V + 1, and a cycle more
  // for sd's flop of it: hw0 has it from V + 1, dpd holds it there; DI-256,
  // lag 2, MA rev 592: the grant reads no 8:1 mux of vdr)
  assign fhwd_cc04h = (tsl_q_cc04h & {NFW{vtd_q_cc04h && hvd_q_cc04h && !vvl_cc04h}}) | hw0_q_cc04h;
  // The EvictR's (DI-256): a slot's victim is dirty (sd: its answer, V + 1,
  // flopped); its grant is the victim's read, once dcu_wb offers a buffer
  // (wof), and the slot stays for its fill's write.
  logic [NFW-1:0] dsl_cc04h, dx_cc04h, chb_cc04h, chw_cc04h, cxb_cc04h, che_cc04h;
  always_comb
    for (int f = 0; f < NFW; f++) dsl_cc04h[f] = vdr_cc04h[sw_q_cc04h[f]] && !CLV;
  assign dx_cc04h  = sd_q_cc04h;
  // wof (dcu_wb's offer, an input) joins after the slots' reduction, not in
  // each slot's term: its cone to the grant flops stays within the stage
  // (NGD-3; its budget's arrival is 2.5).
  // tpf (the port free, late: the leads' bank compare, nm, at the lsb input)
  // joins after the slots' reduction too (NGD-3: lsb's arrival under DCU's
  // flopped ends, AR 590 (b)). ch and its parts keep it, for the checks;
  // the slots' next state reads ch1, the grant without it, under tfw, te or
  // yev, each of which implies tpf.
  logic [NFW-1:0] chb1_cc04h, chw1_cc04h, cxb1_cc04h, ch1_cc04h;
  assign chb1_cc04h = hp_q_cc04h & sv_q_cc04h & fhwd_cc04h & ~dpd_q_cc04h;
  assign chw1_cc04h = chb1_cc04h & ~dx_cc04h;
  assign cxb1_cc04h = chb1_cc04h & dx_cc04h;
  assign ch1_cc04h  = chw1_cc04h | (cxb1_cc04h & {NFW{wof_cc04h}});
  assign chb_cc04h = chb1_cc04h & {NFW{tpf_cc04h}};
  assign chw_cc04h = chb_cc04h & ~dx_cc04h;
  assign cxb_cc04h = chb_cc04h & dx_cc04h;
  assign che_cc04h = cxb_cc04h & {NFW{wof_cc04h}};
  assign ch_cc04h  = chw_cc04h | che_cc04h;
  assign afw_cc04h = |chw1_cc04h && tpf_cc04h;
  assign afe_cc04h = |cxb1_cc04h && wof_cc04h && tpf_cc04h;
  assign af0_cc04h = |(hp_q_cc04h & sv_q_cc04h & fhw_cc04h);
  assign hf0_cc04h = |(sv_q_cc04h & hd_q_cc04h) && af0_cc04h;
  assign af_cc04h = afw_cc04h || afe_cc04h;   // |ch
  `CCV_ASSERT(bctl_af_late, af_cc04h == |ch_cc04h)
  assign hc_cc04h = sv_q_cc04h & hd_q_cc04h;
  assign hf_cc04h = |hc_cc04h && af_cc04h;
  assign hgw_cc04h = |hc_cc04h && afw_cc04h;
  assign hge_cc04h = |hc_cc04h && afe_cc04h;
  // A fill held past its hold (DI-37's KH): rarb withholds the go. To rarb
  // from a flop of its own (fhqo, the slots' next state's), so neither sv nor
  // hd drives the port (NGD-7); the want hold reads the same term (fhi) here.
  assign fhi_cc04h = |(sv_q_cc04h & hd_q_cc04h);
  assign fhq_cc04h = fhqo_q_cc04h;
  `CCV_ASSERT(bctl_fhq_copy, fhqo_q_cc04h == fhi_cc04h)

  // ---- the EvictR (DI-256, MA rev 591) ----
  // dpd: the slot whose valid victim was picked last cycle (V), whose dirty
  // bit (vdr) lands now (V + 1); sd: a slot whose victim is dirty and not yet
  // read, from V + 2 (lag 2). Both, and vent (the head's entry, for the read's G + 1),
  // share one gate, open from flops alone (CG-5) whenever one may change:
  // dpd's on vt and while it is set; sd's clear is te's, on the head's slot,
  // and te needs the bank free (bfg: !acc, flops alone) and no relook (tpf:
  // !xv), so a waiting sd opens the gate only then (vent is read at te + 1).
  logic [NFW-1:0] sdn_cc04h;
  logic [WEB-1:0] vent_q_cc04h;
  // vent's bank: the strap, flopped in the same gate (no path runs from the
  // strap port straight to the output).
  logic [WB-1:0]  vbk_q_cc04h;
  logic           ewt_q_cc04h;
  logic           ev_en_cc04h;
  always_comb begin
    vnt_cc04h = '0;
    for (int f = 0; f < NFW; f++) vnt_cc04h |= se_q_cc04h[f] & {WEB{hp_q_cc04h[f]}};
  end
  assign sdn_cc04h = (sd_q_cc04h | (dpd_q_cc04h & dsl_cc04h)) & ~(cxb1_cc04h & {NFW{wof_cc04h && te_cc04h}});
  `CCV_ASSERT(bctl_ev_dpd_nogrant, !(|(ch_cc04h & dpd_q_cc04h)))
  assign ev_en_cc04h = rst_r01h || vt_q_cc04h || |dpd_q_cc04h ||
                       (|(sd_q_cc04h & hp_q_cc04h & sv_q_cc04h) && !xv_q_cc04h && !acc_cc04h);
  `CCV_ASSERT(bctl_ev_en_te, !te_cc04h || ev_en_cc04h)
  always_ff @(posedge dcu_core_clk) begin
    if (ev_en_cc04h) begin
      dpd_q_cc04h  <= rst_r01h ? '0 : vtn_cc04h & {NFW{hv_cc04h && vvl_cc04h}};
      sd_q_cc04h   <= rst_r01h ? '0 : sdn_cc04h;
      vent_q_cc04h <= vnt_cc04h;
      vbk_q_cc04h  <= WB'(bank_cr00h);
    end
  end
  // ewt: a dirty victim waits and dcu_wb offers no buffer (one flop, ungated:
  // the module's 2%)
  always_ff @(posedge dcu_core_clk)
    ewt_q_cc04h <= !rst_r01h && |sdn_cc04h && !wof_cc04h;
  assign ewt_cc04h  = ewt_q_cc04h;
  assign vr_cc04h   = gevo_q_cc04h;
  assign evr_cc04h  = gevr_q_cc04h;
  assign vent_cc04h = {vbk_q_cc04h, vent_q_cc04h};
  `CCV_ASSERT(bctl_ev_dirty_valid, !(|(dpd_q_cc04h & ~hw0_q_cc04h)))
  `CCV_ASSERT(bctl_ev_head, !te_cc04h || $onehot(che_cc04h))
  // The dirty-row read (dcu_bord's rv, rs): rvp the check's lead (|vs, from
  // a keep copy), rvs its set a cycle on (C + 1: the check's vck, or a
  // fill's lead's set; 6 flops ungated, the module's 2%). dcu_bord takes a
  // fill's lead from dcu_mshr itself.
  (* keep *) logic rvp_q_cc04h;
  logic [WR-1:0]   rsq_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    rvp_q_cc04h <= !rst_r01h && |vsn_nx_cc04h;
    rsq_q_cc04h <= fln_cc03h ? fls_cc03h : vck_q_cc04h;
  end
  assign rvp_cc04h = rvp_q_cc04h;
  assign rvs_cc04h = rsq_q_cc04h;
  `CCV_ASSERT(bctl_rvp_copy, rvp_q_cc04h == |vs_q_cc04h)
  // The slots' next state: a granted one frees, a payload fills one.
  // (tfw implies tpf, so the grant's slots without it: tpf stays out of the
  // slots' next state and the pick; NGD-3, lsb.)
  assign gf_cc04h  = chw1_cc04h & {NFW{tfw_cc04h}};
  `CCV_ASSERT(bctl_tfw_tpf, !(tfw_cc04h || te_cc04h) || tpf_cc04h)
  assign svn_cc04h = (sv_q_cc04h & ~gf_cc04h) | nw_cc04h;
  // The check's pick (above), both ways: with no fill write granted (0) and
  // with the held slots' grant tf (1). tf, late (the queue head's kind in
  // agc), chooses at the end, not ahead of the pick's priority (NGD-1).
  // And both ways again on the payload's set compare (nmg: the margin's,
  // from the fwset input), which reaches the pick through the take and the
  // yield (tsn, sntn); it chooses at the end beside tf (NGD-3: fwset).
  logic [NFW-1:0] svn0_cc04h, svn1_cc04h;
  logic [NFW-1:0] tsnm_cc04h [2];      // tsn, sntn with nmg 0 and 1
  logic [NFW-1:0] sntm_cc04h [2];
  logic [NFW-1:0] vsnv_cc04h [4];      // the pick, [2*nmg + tf]
  logic [WR-1:0]  vckv_cc04h [4];
  assign svn0_cc04h = sv_q_cc04h | nw_cc04h;
  assign svn1_cc04h = (sv_q_cc04h & ~chw1_cc04h) | nw_cc04h;
  always_comb begin
    for (int m = 0; m < 2; m++) begin
      logic tkm, nmm;
      tkm = pa_cc04h || (fl_q_cc04h && m == 0 && (!phd_cc04h || |hof_cc04h));
      nmm = m == 1 || phd_cc04h;
      tsnm_cc04h[m] = (pa_cc04h ? ps_cc04h : phd_cc04h ? hof_cc04h : fsel_q_cc04h) & {NFW{tkm}};
      sntm_cc04h[m] = fsel_q_cc04h & {NFW{fl_q_cc04h && (pa_cc04h || nmm)}};
    end
    for (int v = 0; v < 4; v++) begin
      logic [NFW-1:0] cdn, svn, tsn, sntn;
      svn  = v % 2 == 1 ? svn1_cc04h : svn0_cc04h;
      tsn  = tsnm_cc04h[v / 2];
      sntn = sntm_cc04h[v / 2];
      cdn = (svn & (fpw_q_cc04h | sn_cc04h) & ~vn_cc04h & ~tsn) | sntn;
      vckv_cc04h[v] = '0;
      for (int f = 0; f < NFW; f++) begin
        vsnv_cc04h[v][f] = cdn[f] && !(|(cdn & ocd_cc04h[f]));
        vckv_cc04h[v] = vckv_cc04h[v] | ((sntn[f] ? fs_cc03h : sse_cc04h[f]) & {WR{vsnv_cc04h[v][f]}});
      end
    end
  end
  assign vsn_nx_cc04h = vsnv_cc04h[{nmg_cc04h, tfw_cc04h}];
  assign vck_nx_cc04h = vckv_cc04h[{nmg_cc04h, tfw_cc04h}];
  `CCV_ASSERT(bctl_pick_nmg, tsn_cc04h == tsnm_cc04h[nmg_cc04h] && sntn_cc04h == sntm_cc04h[nmg_cc04h])
  `CCV_ASSERT(bctl_pick_split, svn_cc04h == (tfw_cc04h ? svn1_cc04h : svn0_cc04h))
  // The yield to the fold table's port (above): a held fill once.
`ifdef CCV_CTL_BCTL_ALWAYS_YIELD
  assign ywf_cc04h = pwn_cc02h && af_cc04h;   // the control: a held fill yields every time
`else
  // (ch1: ch without tpf, which hf implies.)
  assign ywf_cc04h = pwn_cc02h && !(hf_cc04h && |(ch1_cc04h & yd_q_cc04h));
`endif
  // A held fill that yields marks its slot (cleared by the slot's next fill).
  logic yev_cc04h;
  assign yev_cc04h   = bfg_cc04h && !mpa_cc04h && hf_cc04h && ywf_cc04h;
  // (yd is in the payload pointer's gate, fs_en below: alone its 4 flops
  // were a small group, CG-4. Its own term there, bf && hf && ywf, is a
  // superset of yev from the module's own flops only (CG-5): yev needs bf,
  // mph clear, ywf's pwn, and hf, a held fill (|hc) and a match in ch without
  // ch's tpf, the one term from the inputs. nw needs fl_q, so the flags
  // change only when fs_en opens.)
  logic yd_ey_cc04h;
  // fhwd without its !vvl term (vvl is a reduction of fvr and rsp, past
  // CG-2's 8 NGD here): a superset of fhwd, so still a superset of yev.
  logic [NFW-1:0] fhwe_cc04h;
  assign fhwe_cc04h  = (tsl_q_cc04h & {NFW{vtd_q_cc04h && hvd_q_cc04h}}) | hw0_q_cc04h;
  assign yd_ey_cc04h = bf_cc04h && !mph_q_cc04h && pwn_cc02h && |hc_cc04h &&
                       |(hp_q_cc04h & sv_q_cc04h & fhwe_cc04h);
  logic [WTS-1:0] sdt_cc04h [NFW];
  always_comb begin
    for (int f = 0; f < NFW; f++) sdt_cc04h[f] = ts_q_cc04h[WTS-1:0] - st_q_cc04h[f];
  end
  // hd's next state (a slot held past KH stays held until it is granted)
  logic [NFW-1:0] hdn_cc04h;
  always_comb begin
    for (int f = 0; f < NFW; f++)
      hdn_cc04h[f] = sv_q_cc04h[f] && !gf_cc04h[f] && !sn_cc04h[f] &&
                     (hd_q_cc04h[f] || sdt_cc04h[f] >= WTS'(KH));
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      sv_q_cc04h   <= '0;
      svm_q_cc04h  <= '0;
      hd_q_cc04h   <= '0;
      fhqo_q_cc04h <= 1'b0;
      vt_q_cc04h   <= 1'b0;
      vtm_q_cc04h  <= 1'b0;
      vtd_q_cc04h  <= 1'b0;
      fu_q_cc04h   <= 1'b0;
      gfa_q_cc04h  <= 1'b0;
      gfam_q_cc04h <= 1'b0;
      gfar_q_cc04h <= 1'b0;
      gev_q_cc04h  <= 1'b0;
      gevm_q_cc04h <= 1'b0;
      gevo_q_cc04h <= 1'b0;
      gevr_q_cc04h <= 1'b0;
      gfs_q_cc04h  <= 1'b0;
      ftfe_q_cc04h <= 1'b0;
    end else begin
      sv_q_cc04h   <= svn_cc04h;
      svm_q_cc04h  <= svn_cc04h;
      // (the slot F+3 writes is 1 old: its stamp is not yet written)
      hd_q_cc04h   <= hdn_cc04h;
      fhqo_q_cc04h <= |(svn_cc04h & hdn_cc04h);
      vt_q_cc04h   <= tk_cc04h;
      vtm_q_cc04h  <= tk_cc04h;
      vtd_q_cc04h  <= tk_cc04h;
      // (a prefetch's fill under INSERT_LRU touches nothing: its victim,
      // the set's PLRU way, stays the next one; MA-70)
      fu_q_cc04h   <= vt_q_cc04h && hv_cc04h && !(ilru_cc04h && |(tsl_q_cc04h & spfe_cc04h));
      gfa_q_cc04h  <= tfw_cc04h;
      gfam_q_cc04h <= tfw_cc04h;
      gfar_q_cc04h <= tfw_cc04h;
      gev_q_cc04h  <= te_cc04h;
      gevm_q_cc04h <= te_cc04h;
      gevo_q_cc04h <= te_cc04h;
      gevr_q_cc04h <= te_cc04h;
      // (stale marks on the confirmed grant alone, never the offer: a spare
      // read marks nothing; DI-73, MA rev 240)
      gfs_q_cc04h  <= MCMARK ? wf_en_cc04h && tpf_cc04h : tfw_cc04h;
      ftfe_q_cc04h <= tfw_cc04h && (wf_en_cc04h ? chg_cc04h : wfc_q_cc04h);
    end
  end
  // The pointers rotate one slot on a payload (fsel), a grant (hp, hpo),
  // each gated: fsel with the stamps' slot it loads, open on a payload and
  // while a stamp slot is set; the heads a cycle after the grant, at W, on
  // gfa (a grant waits on dcu_btag's port, an input, so an enable at the
  // grant would open on every cycle a fill waits; CG-3, CG-5). At W the
  // bank is busy (acc holds gfa), so nothing grants or captures on the
  // stale head; the ring's order (hpm) reads it rotated.
  logic fs_en_cc04h;
  assign fs_en_cc04h = rst_r01h || fl_q_cc04h || |snt_q_cc04h || yd_ey_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (fs_en_cc04h) begin
      for (int f = 0; f < NFW; f++)
        yd_q_cc04h[f] <= !rst_r01h && !nw_cc04h[f] && (yd_q_cc04h[f] || (yev_cc04h && ch1_cc04h[f]));
      fsel_q_cc04h <= rst_r01h ? NFW'(1) :
                      ({fsel_q_cc04h[NFW-2:0], fsel_q_cc04h[NFW-1]} & {NFW{fl_q_cc04h}}) |
                      (fsel_q_cc04h & {NFW{!fl_q_cc04h}});
      snt_q_cc04h  <= fsel_q_cc04h & {NFW{!rst_r01h && fl_q_cc04h && (pa_cc04h || nm_cc04h)}};
    end
  end
  logic hp_en_cc04h;
  assign hp_en_cc04h = rst_r01h || gfa_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (hp_en_cc04h) begin
      hp_q_cc04h  <= rst_r01h ? NFW'(1) : {hp_q_cc04h[NFW-2:0], hp_q_cc04h[NFW-1]};
      hpo_q_cc04h <= rst_r01h ? NFW'(1) : {hp_q_cc04h[NFW-2:0], hp_q_cc04h[NFW-1]};
      hpr_q_cc04h <= rst_r01h ? NFW'(1) : {hp_q_cc04h[NFW-2:0], hp_q_cc04h[NFW-1]};
    end
  end
  `CCV_ASSERT(bctl_hp_late, !gfa_q_cc04h || !bf_cc04h)
  logic fu_en_cc04h;
  assign fu_en_cc04h = vt_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (fu_en_cc04h) begin
      fus_q_cc04h <= sns_q_cc04h;
      fuw_q_cc04h <= vw_cc04h;
    end
  end
  // The next write's fields, in every cycle a write may be granted (from
  // flops, CG-5: the grant's terms but the mispredict and the D2 loser's
  // hit, which are inputs); a grant reads them at W.
  // (from the head's readiness without dcu_btag's port, an input: the group
  // captures a cycle it is not granted as it may anyway; CG-5)
  // (the park's cap, an input (CG-5), may free a cycle for an unheld write
  // whatever reads want the bank: the enable leaves the reads out)
  assign wf_en_cc04h = bf_cc04h && af0_cc04h && (hf0_cc04h || !fp_q_cc04h);
  // The group's own gate skips a cycle in which it already holds what it
  // would capture: it captured since the head last moved (a grant, or its
  // rotation at W), the head's slot took no payload or way since (its
  // fields unchanged), and no other slot's payload changed its mwq bit (an
  // other slot's set against the write's: mwn, that compare from F+2, a
  // cycle ahead, from flops; an other slot's way is not in the group). The
  // fold-change flag (wfc) reads the fold table and still captures on wf_en.
  logic wfh_q_cc04h;   // the group holds the waiting head's fields
  logic wfx_cc04h;     // ... and no longer would (the head's slot, or an mwq bit, changed)
`ifdef CCV_CTL_BCTL_WFH_OTHER
  // The control: an other slot's payload keeps the group held, mwq stale.
  assign wfx_cc04h = |(hp_q_cc04h & (sn_cc04h | vn_cc04h));
`else
  assign wfx_cc04h = |(hp_q_cc04h & (sn_cc04h | vn_cc04h)) ||
                     |(sn_cc04h & ~hp_q_cc04h & (mwq_q_cc04h ^ {NFW{mwn_q_cc04h}}));
`endif
  always_ff @(posedge dcu_core_clk)
    wfh_q_cc04h <= !rst_r01h && !tfw_cc04h && !gfa_q_cc04h &&
                   (wfg_en_cc04h || (wfh_q_cc04h && !wfx_cc04h));
  assign wfg_en_cc04h = wf_en_cc04h && !(wfh_q_cc04h && !wfx_cc04h);
  // Whether the head's fold-table write would change its entry, a cycle
  // ahead from flops: not when the way already holds {valid, the fold} (a
  // line of the same fold refilled), unless the head is the slot F+3 writes
  // now (its fields on the bypass) or a lookup's fold write lands in its set
  // now (the entry then read is not W's). Unchanged, the row stays ungated.
  logic [WR-1:0]  hs_cc04h;
  logic [WWY-1:0] hdw_cc04h;
  logic [WF-1:0]  hfo_cc04h;
  logic [WFE-1:0] he_cc04h;
  logic [NSP-1:0] hsq_cc04h;            // the head's set, predecoded (its row select)
  // ... from its own flop, kept with the head: loaded when hp moves or the
  // head's slot takes a payload (the decode of hp off the row select).
  logic [NSP-1:0] hsq_q_cc04h, hsqn_cc04h;
  logic [NFW-1:0] hpn_cc04h;
  logic           hsq_en_cc04h;
  assign hsq_en_cc04h = rst_r01h || gfa_q_cc04h || |(hpr_q_cc04h & nsl_q_cc04h & {NFW{fl2_q_cc04h}});
  always_comb begin
    hpn_cc04h  = gfa_q_cc04h ? {hpr_q_cc04h[NFW-2:0], hpr_q_cc04h[NFW-1]} : hpr_q_cc04h;
    hsqn_cc04h = '0;
    for (int f = 0; f < NFW; f++) hsqn_cc04h = hsqn_cc04h | (spe_cc04h[f] & {NSP{hpn_cc04h[f]}});
  end
  always_ff @(posedge dcu_core_clk) begin
    if (hsq_en_cc04h) hsq_q_cc04h <= rst_r01h ? '0 : hsqn_cc04h;
  end
  logic [WAYS*WFE-1:0] hrw_cc04h;       // its row
  always_comb begin
    hs_cc04h = '0; hdw_cc04h = '0; hfo_cc04h = '0;
    hsq_cc04h = hsq_q_cc04h;
    for (int f = 0; f < NFW; f++)
      if (hpr_q_cc04h[f]) begin
        hs_cc04h  = hs_cc04h  | ss_q_cc04h[f];
        hdw_cc04h  = hdw_cc04h  | sw_q_cc04h[f];
        hfo_cc04h = hfo_cc04h | sf_q_cc04h[f];
      end
    // (the row first, then the way: the way's select drives one row)
    hrw_cc04h = '0;
    for (int r = 0; r < NSET; r++)
      if (hsq_cc04h[NRL + (r >> WRL)] && hsq_cc04h[r & (NRL - 1)])
        hrw_cc04h = hrw_cc04h | ft_q_cc03h[r];
    he_cc04h = hrw_cc04h[hdw_cc04h*WFE +: WFE];
    chg_cc04h = |(hpr_q_cc04h & (sn_cc04h | vn_cc04h)) || he_cc04h != {1'b1, hfo_cc04h} ||
                (pw_cc02h && pes_q_cc02h[0] == hs_cc04h);
  end
  // The next write's fields, AND-OR selected by hp (one-hot from reset), so
  // that one enable, wf_en, opens the whole group.
  logic [WWY-1:0]  hwe_cc04h;
  logic [WF-1:0]   hfe_cc04h;
  logic [WFB-1:0]  hbe_cc04h;
  logic [NSP-1:0]  hpe_cc04h;
  // The way decoded per entry before the select, so the decode is off the
  // select's path (wfo, NGD-1).
  logic [WAYS-1:0] hwd_cc04h, vwd_cc04h;
  assign vwd_cc04h = WAYS'(1) << vw_cc04h;
  always_comb begin
    hwd_cc04h = '0;
    for (int f = 0; f < NFW; f++)
      hwd_cc04h = hwd_cc04h | ((vn_cc04h[f] ? vwd_cc04h : WAYS'(1) << sw_q_cc04h[f]) & {WAYS{hp_q_cc04h[f]}});
  end
  always_comb begin
    hse_cc04h = '0; hwe_cc04h = '0; hfe_cc04h = '0; hbe_cc04h = '0; hpe_cc04h = '0;
    for (int f = 0; f < NFW; f++) begin
      hse_cc04h = hse_cc04h | (sse_cc04h[f] & {WR{hp_q_cc04h[f]}});
      hwe_cc04h = hwe_cc04h | (swe_cc04h[f] & {WWY{hp_q_cc04h[f]}});
      hfe_cc04h = hfe_cc04h | (sfe_cc04h[f] & {WF{hp_q_cc04h[f]}});
      hbe_cc04h = hbe_cc04h | (sbe_cc04h[f] & {WFB{hp_q_cc04h[f]}});
      hpe_cc04h = hpe_cc04h | (spe_cc04h[f] & {NSP{hp_q_cc04h[f]}});
    end
  end
  (* keep *) logic [WR+WWY-1:0] wfa_q_cc04h;   // the SRAM's address
  (* keep *) logic [WFB-1:0] wfb_q_cc04h;   // wdb's (NGD-7)
  (* keep *) logic [WFB-1:0] wfbi_q_cc04h;   // the SRAMs' copy (NGD-7)
  always_ff @(posedge dcu_core_clk) begin
    if (wfg_en_cc04h) begin
      wfs_q_cc04h <= hse_cc04h;
      wfa_q_cc04h <= {hse_cc04h, hwe_cc04h};
      wfk_q_cc04h <= {hse_cc04h, hwe_cc04h};
      wsp_q_cc04h <= hpe_cc04h;
      for (int t = 0; t < NFW; t++) mwq_q_cc04h[t] <= psame(hpe_cc04h, spe_cc04h[t]);
      wfw_q_cc04h <= hwe_cc04h;
      wfo_q_cc04h <= hwd_cc04h;
      wms_q_cc04h <= hse_cc04h;   // the outputs' copies (dcu_btag's RMW at W)
      wmw_q_cc04h <= hwe_cc04h;
      wff_q_cc04h <= hfe_cc04h;
      wfb_q_cc04h <= hbe_cc04h;
      wfbi_q_cc04h <= hbe_cc04h;
    end
  end
  always_ff @(posedge dcu_core_clk) if (wf_en_cc04h) wfc_q_cc04h <= chg_cc04h;

  // dcu_fix's payload, a cycle after its lead (CG-5).
  // The rewrite's cancel (DCU tab, slice 2 part 3, "The CE rewrite's
  // cancel"): a fill's write to the rewrite's {set, way} once its read is
  // granted (fk, until the next read's grant) or while its write waits
  // (fkn) makes the write a read, so a replaced line is never written over
  // with the old one; dcu_fix drops a rewrite cancelled before its read.
  // fa holds the read's {set, way} from its payload through the write's.
  logic fk_q_cc04h;
  logic fkn_cc04h, fkc_cc04h, fk_en_cc04h;
  // (a booked write on the row cancels it as a fill's does: the store's
  // merged word carries fresh check bits; DI-188)
  assign fkn_cc04h = (gfa_q_cc04h && {wfs_q_cc04h, wfw_q_cc04h} == fa_q_cc04h) || (gb_q_cc04h && ba_q_cc04h == fa_q_cc04h);
  assign fkc_cc04h = gx_q_cc04h && !fw_q_cc04h;   // the next read's grant clears it
  assign fk_en_cc04h = rst_r01h || fkc_cc04h || fkn_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (fk_en_cc04h) fk_q_cc04h <= !rst_r01h && !fkc_cc04h;
  end
  logic f_en_cc04h, fw_en_cc04h, fkk_cc04h;
  assign f_en_cc04h = fxv_q_cc04h;
`ifdef CCV_CTL_BCTL_FIX_NOKILL
  // The control: the cancel ignored, a replaced line's old data written.
  assign fkk_cc04h = 1'b0;
`else
  assign fkk_cc04h = fk_q_cc04h || fkn_cc04h;
`endif
  assign fw_en_cc04h = fxv_q_cc04h || fkk_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (fw_en_cc04h) fw_q_cc04h <= fxv_q_cc04h && fxw_cc04h && !fkk_cc04h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (f_en_cc04h) fa_q_cc04h <= fxa_cc04h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (f_en_cc04h) fao_q_cc04h <= fxa_cc04h;
  end
  logic ba_en_cc04h;
  assign ba_en_cc04h = bhq_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (ba_en_cc04h) ba_q_cc04h <= bwa_cc04h;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (ba_en_cc04h) bao_q_cc04h <= bwa_cc04h;
  end
  `CCV_ASSERT(bctl_ba_copy, !gb_q_cc04h || ba_q_cc04h == bao_q_cc04h)
  // The pin check (MA rev 571 (4b)): loaded at W - 2 by bh's own copy, so
  // wck names the booked write at W - 1 and dcu_park answers at W, the
  // write's cycle (gb).
  logic wck_en_cc04h;
  assign wck_en_cc04h = sgd_q_cc04h[GAP-5];
  (* keep *) logic [WR+WWY-1:0] wck_q_cc04h;    // the outputs'
  (* keep *) logic [WR+WWY-1:0] wcki_q_cc04h;   // wck again, for the assertion
  always_ff @(posedge dcu_core_clk) begin
    if (wck_en_cc04h) begin
      wck_q_cc04h  <= WCKI ? '0 : bha_cc04h;
      wcki_q_cc04h <= bha_cc04h;
    end
  end
  `CCV_ASSERT(bctl_wck_write, WCKI || !gb_q_cc04h || wcki_q_cc04h == ba_q_cc04h)
  `CCV_ASSERT(bctl_wpin_store, !(gb_q_cc04h && wpin_cc04h))
  `CCV_ASSERT(bctl_ba_held, !gb_q_cc04h || ba_q_cc04h == bwa_cc04h)
  `CCV_ASSERT(bctl_wf_held, !(wf_en_cc04h && !wfg_en_cc04h) ||
              {wfa_q_cc04h, wsp_q_cc04h, wff_q_cc04h, wfb_q_cc04h} == {hse_cc04h, hwe_cc04h, hpe_cc04h, hfe_cc04h, hbe_cc04h})
  // (and mwq: an other slot's payload under a held group, DI-242)
  logic [NFW-1:0] mwqe_cc04h;
  always_comb for (int f = 0; f < NFW; f++) mwqe_cc04h[f] = psame(hpe_cc04h, spe_cc04h[f]);
  `CCV_ASSERT(bctl_wf_held_mwq, !(wf_en_cc04h && !wfg_en_cc04h) || mwq_q_cc04h == mwqe_cc04h)
  `CCV_ASSERT(bctl_hp_onehot, $onehot(hp_q_cc04h))
  `CCV_ASSERT(bctl_hpr_copy, hpr_q_cc04h == hp_q_cc04h)
  // The checks' sets from the slots: vck's (the window's check), and the
  // slot checked last cycle's from its own flops.
  `CCV_ASSERT(bctl_np_check_set, vs_q_cc04h == '0 ||
              (npv_cc04h[3] ? npk_cc04h[3] : npk_cc04h[0]) == pdec(vck_q_cc04h))
  `CCV_ASSERT(bctl_rdx_copy, rdx_cc04h == (ce_cc04h && !wei_q_cc04h))
  logic [NSP-1:0] hsqc_cc04h;           // (the check's: the head's set from its slot)
  always_comb begin
    hsqc_cc04h = '0;
    for (int f = 0; f < NFW; f++) hsqc_cc04h = hsqc_cc04h | (sp_q_cc04h[f] & {NSP{hp_q_cc04h[f]}});
  end
  `CCV_ASSERT(bctl_hsq_head, !(|(hp_q_cc04h & sv_q_cc04h)) || hsq_q_cc04h == hsqc_cc04h)

  // The fill's tag RMW (DI-25, DI-72, DI-73): the offer is the write
  // group's gate (every grant's, from flops); at W the confirmation is the
  // data write's own flop (gfd, wdv's) and the fill's set and way the write
  // group's own copies.
  // mc is wf_en computed again from vt's, hv's and tsl's copies, so their
  // originals' paths into the write group stay off the output (NGD-7).
  logic af0m_cc04h;
  assign af0m_cc04h = |(hp_q_cc04h & svm_q_cc04h &
                        ((tslm_q_cc04h & {NFW{vtm_q_cc04h && hvm_q_cc04h}}) | hw0_q_cc04h));
  assign mc_cc04h  = !((gn_q_cc04h && !dropm_q_cc03h && am_q_cc04h) || gq_q_cc04h ||
                       gr_q_cc04h || gx_q_cc04h || gfam_q_cc04h || gb_q_cc04h || gpm_q_cc04h || gevm_q_cc04h) && af0m_cc04h && (|(svm_q_cc04h & hd_q_cc04h) || !fp_q_cc04h);
  assign mw_cc04h  = gfd_q_cc04h;
  assign ms_cc04h  = wms_q_cc04h;
  assign mwy_cc04h = wmw_q_cc04h;
  `CCV_ASSERT(bctl_rmw_port_free, !tf_cc04h || tpf_cc04h)
  `CCV_ASSERT(bctl_rmw_offered, !tf_cc04h || wf_en_cc04h)
  `CCV_ASSERT(bctl_mc_copy, mc_cc04h == wf_en_cc04h)
  `CCV_ASSERT(bctl_svm_copy, svm_q_cc04h == sv_q_cc04h)
  `CCV_ASSERT(bctl_rmw_at_w, !gfa_q_cc04h || {wms_q_cc04h, wmw_q_cc04h} == {wfs_q_cc04h, wfw_q_cc04h})

  // ---- the outputs ----------------------------------------------------------
  // The SRAM: a new lookup's {set, predicted way}, else the flopped access.
  // The grants are one-hot (at most one of new, fix, re-read, waiter), so the
  // select is an AND-OR; with none, ce is low and sa is unread.
  assign sa_cc04h      = ({seto_q_cc03h, pw_cc04h} & {(WR+WWY){gno_q_cc04h}}) |
                         (fao_q_cc04h & {(WR+WWY){gxo_q_cc04h}}) |
                         (ra_q_cc04h & {(WR+WWY){gro_q_cc04h}}) |
                         (gao_q_cc04h & {(WR+WWY){gqo_q_cc04h}}) |
                         (wfa_q_cc04h & {(WR+WWY){gfo_q_cc04h}}) |
                         (bao_q_cc04h & {(WR+WWY){gbo_q_cc04h}}) |
                         ({prs_q_cc04h, prw_q_cc04h} & {(WR+WWY){gpo_q_cc04h}});
  assign ce_cc04h      = (gnc_q_cc04h && !dropo_q_cc03h && amo_q_cc04h) || ceo_q_cc04h;
  assign we_cc04h      = weo_q_cc04h;
  assign wdv_cc04h     = gfd_q_cc04h;
  assign wdb_cc04h     = wfb_q_cc04h;
  assign fxg_cc04h     = gxg_q_cc04h;
  assign av_cc04h      = av_q_cc04h;
  assign arid_cc04h    = arid_q_cc04h;
  assign aslot_cc04h   = aslot_q_cc04h;
  assign alate_cc04h   = alate_q_cc04h;
  assign aage_cc04h    = aage_q_cc04h;
  assign avl_cc04h     = avl_q_cc04h;
  assign aown_cc04h    = aown_q_cc04h;
  assign aoslot_cc04h  = aoslot_q_cc04h;
  assign dv_cc04h      = dvo_q_cc04h;
  assign mslot_cc04h   = mslot_q_cc04h;
  assign rov_cc04h     = rov_q_cc04h;
  assign rstp_cc04h    = hst_q_cc04h;
  assign rpa_cc04h     = ypa_q_cc04h;
  assign rrid_cc04h    = yrid_q_cc04h;
  assign rop_cc04h     = yop_q_cc04h;
  assign rexcl_cc04h   = yexc_q_cc04h;
  assign rfold_cc04h   = yfld_q_cc04h;
  assign rsti_cc04h    = ysti_q_cc04h;
  assign sg_cc04h      = gqo_q_cc04h && gwko_q_cc04h;
  assign sga_cc04h     = sgao_q_cc04h;
  assign sgi_cc04h     = sgi_q_cc04h;
  assign sal_cc04h     = sal_p_q_cc04h;
  assign sav_cc04h     = sav_p_q_cc04h;
  assign srid_cc04h    = srid_q_cc04h;
  assign sslot_cc04h   = sslot_q_cc04h;
  assign ent_ret_cc04h = er_q_cc04h;
  assign xv_cc04h      = xvo_q_cc04h;
  assign xs_cc04h      = xs_q_cc04h;
  assign ppop_cc04h    = pp_q_cc04h;
  assign kl_cc04h      = kl_q_cc04h;
  assign kpa_cc04h     = kpa_q_cc04h;
  assign khd_cc04h     = khd_q_cc04h;
  assign pu_cc04h      = puo_q_cc04h;
  assign xl_cc04h      = xl_q_cc04h;
  assign pav_cc04h     = pavq_q_cc04h;
  assign bkw_cc04h     = bkw_q_cc04h;
  assign vck_set_cc04h = vck_q_cc04h;
  assign wck_set_cc04h = wck_q_cc04h[WWY +: WR];
  assign wck_way_cc04h = wck_q_cc04h[WWY-1:0];
  assign sck_set_cc04h = gas_q_cc04h;
  assign ds_set_cc06h  = arow_q_cc06h[WWY +: WR];
  assign ds_way_cc06h  = arow_q_cc06h[WWY-1:0];
  assign ds_rid_cc04h  = arid_q_cc04h;   // (held through D4: the next answer's D2 is D4 at the earliest)
  assign ds_hit_cc04h  = 1'b1;
  assign ds_og_cc04h   = 1'b0;
  assign ds_miss_cc04h = 1'b0;

  // ---- the CHECKs -------------------------------------------------------------
  // One lookup a bank a cycle (MIU's A2, MA-27).
  `CCV_ASSERT(bctl_pick_onehot, $onehot0(pk_q_cc02h))
  // The half-rate bank: never two accesses running (AR 364).
  logic acc_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) acc_q_cc04h <= 1'b0;
    else          acc_q_cc04h <= acc_cc04h;
  end
  `CCV_ASSERT(bctl_half_rate, !(acc_q_cc04h && acc_cc04h))
  // The booked write's access is its own (DI-188): bh kept W - 1 free, so
  // nothing runs at its grant (W - 1) or meets it at W; the bank order
  // keeps the re-read behind it (DI-240; the control lets it in).
  `CCV_ASSERT(bctl_book_free, !(bw_cc04h && acc_cc04h) &&
              !(gb_q_cc04h && (gr_q_cc04h || gq_q_cc04h || gx_q_cc04h || gfa_q_cc04h || gn_q_cc04h || gp_q_cc04h || gev_q_cc04h)))
  // The park's go takes a free access (MA rev 576-579): the want hold kept
  // its cycle, and rarb withheld it on a booking (bkw).
  `CCV_ASSERT(bctl_park_go_free, !(pkg_cc04h && (acc_cc04h || bh_cc04h || bw_cc04h)))
  // A mispredict's lookup had the access before, so its cycle is free.
  `CCV_ASSERT(bctl_mp_free, !(mp_cc04h && acc_cc04h))
  // A held re-read never shares its set with the booked write (the lead
  // compare held any lead behind a booked same-set store), nor waits for
  // a second mispredict (no lead is granted while it waits).
  `CCV_ASSERT(bctl_reread_hold, !(mph_q_cc04h && (mp_cc04h ||
              (gb_q_cc04h && ba_q_cc04h[WWY +: WR] == ra_q_cc04h[WWY +: WR]))))
  // No tag hit without a fold match (MIU's pa_fold is the tags' fold), but
  // where the fold row was read inside the fill's margin (DI-42).
  `CCV_ASSERT(bctl_hit_needs_fold, !(wn_q_cc04h && hit_cc04h && !am2_q_cc04h && !mg2_q_cc04h))
  // The fold table's second writer (DA's ruling (b) on DI-41, OA-479): the
  // fill's write never meets the store's fold write at the one write port;
  // no granted lookup answers from a fold row read in the fill's write cycle
  // or the next (it takes the re-read, DI-42); no fill's victim snapshot
  // reads such a row.
  `CCV_ASSERT(bctl_ft_one_writer, !(gfa_q_cc04h && pw_cc02h))
  `CCV_ASSERT(bctl_qh_copies, qha_q_cc04h == qh_q_cc04h && qhk_q_cc04h == qh_q_cc04h)
  `CCV_ASSERT(bctl_skw_ahead, !(lq_q_cc04h || wn_q_cc04h) ||   // captured at the D1 before
              (s1k_q_cc04h | s2k_q_cc04h) == ((WAYS'(1) << kwa_q_cc04h[WWY-1:0]) &
                {WAYS{(kw1_q_cc04h || kw2_q_cc04h) && set_q_cc04h == kwa_q_cc04h[WWY +: WR]}}) &&
              s2k_q_cc04h == ((s1k_q_cc04h | s2k_q_cc04h) & {WAYS{kw2_q_cc04h}}))
  `CCV_ASSERT(bctl_ftfe_copy, ftfe_q_cc04h == (gfa_q_cc04h && wfc_q_cc04h))
  // The port (DI-46): its credits hold it to PD entries; its head waits for
  // at most NFW fills (each one that yielded to it once); a held fill waits
  // at most HW cycles (DI-37: K + gap + 1 + 11 + 1 in the model's terms).
  `CCV_ASSERT(bctl_port_overflow, !(fwe_q_cc01h && &pvs_cc02h))
  // The wait counters below are the assertions' own state, gated like any
  // register: open while a head waits or a count is left to clear.
  logic [3:0] phw_q_cc03h;
  logic       phw_en_cc03h, phwc_cc02h;
  assign phw_en_cc03h = rst_r01h || pv_q_cc02h[0] || |phw_q_cc03h;
  assign phwc_cc02h   = rst_r01h || !pv_q_cc02h[0] || pw_cc02h;
  always_ff @(posedge dcu_core_clk) begin
    if (phw_en_cc03h)
      phw_q_cc03h <= phwc_cc02h ? 4'd0 : phw_q_cc03h + 4'(phw_q_cc03h != 4'hf);
  end
  `CCV_ASSERT(bctl_port_wait, phw_q_cc03h <= 4'(NFW))
  // The wait is bounded by 16 (HW, where the FIFO is blocked), the bank's
  // entry credits (QD) and the pipeline to D2 (DI-72, MA rev 239).
  localparam int HW  = 4 * NFW;
  localparam int HWB = HW + QD + 4;
  logic [5:0] hw_q_cc04h [NFW];
  logic       hw_ok_cc04h, hw_en_cc04h, hwnz_cc04h;
  always_comb begin
    hwnz_cc04h = 1'b0;
    hwo_cc04h  = 1'b0;
    for (int f = 0; f < NFW; f++) begin
      hwnz_cc04h = hwnz_cc04h || (|hw_q_cc04h[f]);
      hwo_cc04h  = hwo_cc04h || hw_q_cc04h[f] >= 6'(HW);
    end
  end
  assign hw_en_cc04h = rst_r01h || |(sv_q_cc04h & hd_q_cc04h) || hwnz_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (hw_en_cc04h)
      for (int f = 0; f < NFW; f++)
        hw_q_cc04h[f] <= (rst_r01h || !(sv_q_cc04h[f] && hd_q_cc04h[f]) || gf_cc04h[f])
                       ? 6'd0 : hw_q_cc04h[f] + 6'(hw_q_cc04h[f] != 6'h3f);
  end
  // (a slot that found its set pinned out waits for the re-read, and the
  // fills behind it in order with it: the bound restarts when no slot is
  // pin-waiting; pns counts the cycles since one was. A dirty victim's
  // EvictR waiting for dcu_wb's offer (ewt) restarts it the same way: that
  // wait is dcu_wb's, outside this bound; DI-256)
  logic [5:0] pns_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    pns_q_cc04h <= (rst_r01h || |(sv_q_cc04h & pnv_q_cc04h) || ewt_q_cc04h)
                 ? 6'd0 : pns_q_cc04h + 6'(pns_q_cc04h != 6'h3f);
  end
  always_comb begin
    hw_ok_cc04h = 1'b1;
    for (int f = 0; f < NFW; f++)
      if (hw_q_cc04h[f] > 6'(HWB) && pns_q_cc04h > 6'(HWB)) hw_ok_cc04h = 1'b0;
  end
  `CCV_ASSERT(bctl_fill_held_wait, hw_ok_cc04h)
  `CCV_ASSERT(bctl_ft_lookup_margin, !(wn_q_cc04h && hit_cc04h && mg2_q_cc04h && !mp_cc04h && !dst_cc04h))
  // Tag-stale (DI-70): a stale head never takes the bank; a relook's result
  // comes in a cycle with no D2 lookup, and its R+4 with no D3 push nor
  // head pop beside it.
  `CCV_ASSERT(bctl_stale_no_access, !(popq_cc04h && hsk_cc04h))
  // The head's flag (a cycle ahead) is its entry's, a write's mark at W+1
  // included; a held head (DI-158) never takes the bank either.
  `CCV_ASSERT(bctl_head_flag, hs_q_cc04h == (qne_cc04h && (qs_q_cc04h[qh_q_cc04h] || (!NOSTALE && qml_cc04h[qh_q_cc04h]))))
  `CCV_ASSERT(bctl_held_no_access, !(popq_cc04h && hnw_q_cc04h))
  `CCV_ASSERT(bctl_relook_free, !(x3_q_cc04h && (wn_q_cc04h || lq_q_cc04h)))
  `CCV_ASSERT(bctl_relook_alone, !(x4m_cc04h && (mwt_cc04h || popq_cc04h)))
  `CCV_ASSERT(bctl_ft_fill_margin,
              !(tk_cc04h && ((ftfe_cc04h && wfs_q_cc04h == sset_cc04h) ||
                             (ftp_q_cc04h && ftps_q_cc04h == sset_cc04h))))
  // No two fills hold one way (MA rev 184): no two slots with their ways, nor
  // a slot and the write at W, name the same {set, way}.
  logic one_fpw_cc04h;
  always_comb begin
    one_fpw_cc04h = 1'b1;
    for (int f = 0; f < NFW; f++) begin
      if (sv_q_cc04h[f] && fhw_cc04h[f] && gfa_q_cc04h &&
          sse_cc04h[f] == wfs_q_cc04h && swe_cc04h[f] == wfw_q_cc04h)
        one_fpw_cc04h = 1'b0;
      for (int t = f + 1; t < NFW; t++)
        if (sv_q_cc04h[f] && fhw_cc04h[f] && sv_q_cc04h[t] && fhw_cc04h[t] &&
            sse_cc04h[f] == sse_cc04h[t] && swe_cc04h[f] == swe_cc04h[t])
          one_fpw_cc04h = 1'b0;
    end
  end
  `CCV_ASSERT(bctl_one_fill_per_way, one_fpw_cc04h)
  // A slot waits for its snapshot at most 2 x (NFW - 1) + 1 cycles from F+2
  // (MA rev 184), and a cycle more for each other slot's lead that takes
  // its check (MA rev 464, (b)): only slots with their ways write a set, oldest first. One
  // whose set had every way reserved or pinned waits for the re-read (MA rev
  // 408), unbounded here: pnv marks it, from its no-victim snapshot to the
  // victim it finds (or its slot's next payload); the candidate order
  // reads it too (above).
  // (pnv is written in hw0's gate, above.) The bound, 4 x (NFW - 1) + 2
  // from F+2, is the bench model's; sdt counts from F+1 (the stamp is
  // ts - 1), so it is one more here. A slot's no-victim snapshot at the
  // bound is in time: pnv marks it a cycle later (DI-243; seen with every
  // fill to one or two sets, bctl_tb --sets).
  logic snap_wait_ok_cc04h;
  always_comb begin
    snap_wait_ok_cc04h = 1'b1;
    for (int f = 0; f < NFW; f++)
      if (sv_q_cc04h[f] && fpw_q_cc04h[f] && !pnv_q_cc04h[f] && sdt_cc04h[f] > WTS'(4 * (NFW - 1) + 3))
        snap_wait_ok_cc04h = 1'b0;
  end
  `CCV_ASSERT(bctl_snap_wait, snap_wait_ok_cc04h)
  // The flopped count flags match the count.
  `CCV_ASSERT(bctl_qn_flags, qne_q_cc04h == (qn_q_cc04h != '0) && qn1_q_cc04h == (qn_q_cc04h > (WQ+1)'(1)))
  // The credits hold the queue to its depth (MA-25).
  `CCV_ASSERT(bctl_queue_depth, !(push_cc04h && !popq_cc04h && qn_q_cc04h == (WQ+1)'(QD)))
  // Every lookup finds an entry (its credit), and dcu_mshr's outcomes come
  // where expected, one a bank a cycle.
  `CCV_ASSERT(bctl_entry_free, !v_cc03h || |fe_q_cc04h)
  `CCV_ASSERT(bctl_outcome_d3, !(d3x_cc04h && d3p_q_cc04h) || ov_cc04h)
  `CCV_ASSERT(bctl_outcome_retry, !rg2_q_cc04h || ov_cc04h)
  `CCV_ASSERT(bctl_outcome_one, !(d3x_cc04h && d3p_q_cc04h && rg2_q_cc04h))
  `CCV_ASSERT(bctl_outcome_stray, !ov_cc04h || (d3x_cc04h && d3p_q_cc04h) || rg2_q_cc04h)
  `CCV_ASSERT(bctl_grant_offered, !gnt_cc04h || rov_q_cc04h)
  `CCV_ASSERT(bctl_waiters, mn_q_cc04h == (WQ+1)'($countones(mw_q_cc04h)))
  `CCV_ASSERT(bctl_mh1_onehot, mh1o_q_cc04h == QD'(1) << mh1_q_cc04h)
  `CCV_ASSERT(bctl_mq_second, (mtw_cc04h == mh1_cc04h) == (mn_q_cc04h == (WQ+1)'(2)))
  // A fill finds a slot and a way no other fill reserves (DI-39).
  `CCV_ASSERT(bctl_fill_same, !gfa_q_cc04h || wfc_q_cc04h ||
                              ft_q_cc03h[wfs_q_cc04h][wfw_q_cc04h*WFE +: WFE] == {1'b1, wff_q_cc04h})
  `CCV_ASSERT(bctl_fill_slot, !fl_q_cc04h || !(|(fsel_q_cc04h & sv_q_cc04h)))
  `CCV_ASSERT(bctl_fill_victim, !(vt_q_cc04h && hv_cc04h) || !rsp_cc04h[vw_cc04h])
  // The payload's snapshot is the candidate's: its lead named it.
  `CCV_ASSERT(bctl_vck_pay, !fl_q_cc04h || vs2_q_cc04h == '0)
  `CCV_ASSERT(bctl_fill_grant_one, !tf_cc04h || $onehot(ch_cc04h))
  `CCV_ASSERT(bctl_tag_onehot, !(wn_q_cc04h || lq_q_cc04h) || $onehot0(way_cc04h))

  // ---- the data SRAMs (DI-87 (1)(a)) ---------------------------------------
  // The write data: the granted fill's buffer or dcu_fix's line, one hot
  // from the grant flops (a write takes one of them; a read leaves wdata
  // unread).
  logic [NI*CWD-1:0] wd_cc04h;
  always_comb begin
    wd_cc04h = (fxd_cc04h & {(NI*CWD){gxi_q_cc04h}}) | (bmd_cc04h & {(NI*CWD){gbi_q_cc04h}});
    for (int b = 0; b < NFB; b++)
      for (int i = 0; i < NI; i++)
        wd_cc04h[i*CWD +: CWD] |= {fbc_cc04h[(b*NI + i)*RC +: RC], fbd_cc04h[(b*NI + i)*KD +: KD]} &
`ifdef CCV_CTL_BCTL_WDSEL
                                  {CWD{gfi_q_cc04h && wfbi_q_cc04h == WFB'(b + 1)}};   // the control: the next buffer's line
`else
                                  {CWD{gfi_q_cc04h && wfbi_q_cc04h == WFB'(b)}};
`endif
  end
  // The read's lead and its row, a cycle on.
  // (rd from rdx's copies: ce's flops drive ce alone, within its 4; NGD-7)
  assign rd_cc04h = rdx_cc04h;
  logic rr_en_cc04h;
  assign rr_en_cc04h = rd_cc04h;
  (* keep *) logic [WR+WWY-1:0] rr_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (rr_en_cc04h) rr_q_cc05h <= sa_cc04h;
  end
  assign rrow_cc05h = rr_q_cc05h;
  // The answer's row for dcu_park's descriptor (D4): the read's, taken at
  // D2 under the answer's lead and held through D4 (the next answer's lead
  // is at D4 at the earliest, one access every other cycle).
  logic aw_en_cc04h;
  assign aw_en_cc04h = avl_q_cc04h;
  always_ff @(posedge dcu_core_clk) begin
    if (aw_en_cc04h) arow_q_cc06h <= rr_q_cc05h;
  end
  // The array gate: open on an access's edge (ce) and on the edge after it,
  // a read's data edge or a write's busy one: the macro samples ce at every
  // edge it gets, so it must see the 0 after an access (its every-other-
  // cycle rule, sram_ce_every_other, reads that sample).
  logic acp_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) acp_q_cc05h <= 1'b0;
    else          acp_q_cc05h <= ce_cc04h;
  end
  logic  dcg_en_cc05h;
  assign dcg_en_cc05h = ce_cc04h || acp_q_cc05h;
  logic dat_clk;
  ccv_common_array_cg u_dcg (.clk(dcu_core_clk), .en(dcg_en_cc05h), .test_en(1'b0), .gclk(dat_clk));
  for (genvar i = 0; i < NI; i++) begin : g_dat
    ccv_common_sram_1rw #(.W(CWD), .D(NSET * WAYS), .DATA_W(KD), .ECC_K(KD)) u_dat (
      .clk   (dat_clk),
      .ce    (ce_cc04h),
      .we    (wei_q_cc04h),
      .addr  (sa_cc04h),
      .wdata (wd_cc04h[i*CWD +: CWD]),
      .rdata (rdata_cc06h[i*CWD +: CWD]));
  end
  `CCV_ASSERT(bctl_wd_onehot, !wei_q_cc04h || $onehot({gxi_q_cc04h, gfi_q_cc04h, gbi_q_cc04h}))
  `CCV_ASSERT(bctl_dat_copies, {wei_q_cc04h, gfi_q_cc04h, gxi_q_cc04h, wfbi_q_cc04h, gbi_q_cc04h} ==
                               {weo_q_cc04h, gfd_q_cc04h, gxg_q_cc04h, wfb_q_cc04h, gbo_q_cc04h})
endmodule
`undef CCV_CLK
`undef CCV_RST
