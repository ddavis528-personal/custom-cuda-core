// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-params.py from params/ccv_params.json.
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.

`ifndef CCV_PARAMS_PKG_SV
`define CCV_PARAMS_PKG_SV

// A parameter package is a CATALOGUE: it declares every machine
// parameter, and no single module uses all of them. That is the
// intended shape, not an oversight, so the unused-parameter
// warning is turned off for this file only -- narrowly, and here
// rather than at the instantiation site, so a genuinely unused
// parameter on a hand-written module still gets caught.
/* verilator lint_off UNUSEDPARAM */

// Values that follow from decisions already made. Nothing here
// is expected to move.
package ccv_params_pkg;

  // Lanes per warp. A logical GPR holds 32 lanes, one element each, at every chwidth.
  // settled by the ISA -- not a knob (ISA v1.6 §1 -- warp width, settled)
  localparam int CCV_WARP_LANES = 32;

  // Architectural GPRs. 16 x 1024 bit = 2 KB per warp.
  // settled by the ISA -- not a knob (ISA v1.6 §1, O-25)
  localparam int CCV_GPRS = 16;

  // Logical predicates. A performance parameter, not a structural ceiling.
  // ISA-level, still provisional (ISA v1.6 §1 -- provisional pending compiler data; measured pressure 1-2 of 4)
  localparam int CCV_PREDS = 4;

  // Global address width.
  // settled by the ISA -- not a knob (ISA v1.6 §1)
  localparam int CCV_ADDR_BITS = 48;

  // Physical datapath width.
  // settled by the ISA -- not a knob (ISA v1.6 §1 -- 32 lanes x 32 bits)
  localparam int CCV_DATAPATH_BITS = 1024;

  // Tier-1 resident warps, SMT-4 equivalent. Four slots covering a DRAM latency near 1000 cycles requires that demotion happen only on TRUE misses -- demoting on short stalls would need roughly 84 warps to keep 4 slots busy.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_TIER1_WARPS = 4;

  // Warps parked in PCA. 32 total contexts.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_PARKED_WARPS = 28;

  // Places in PCA's parked array, the count RAU's free list and PCA's storage take: three more than CCV_PARKED_WARPS (DA rev 139, PF-55: three spares carry 32 warps' demotion traffic, AR 461; about +2.1 KiB of PCA SRAM and the place index stays 5 bits, AR 464; one spare before). RAU reserves a place when it sends a demote, and frees it once the restore is done. With every context live (4 slots, 28 parked), a demotion goes into a spare, and the restore it makes room for frees the next; with no spare, a full core could not demote until a warp exited (AR 431 (2)). The spare fits in the padding of PCA's SRAM rows (AR 431 (3)). The skeleton's RAU stub reads CCV_RAU_PLACES, when set, as a test override of this count.  Derived: = CCV_PARKED_WARPS + 3.  Requires: CCV_PCA_PLACES > CCV_PARKED_WARPS.
  // decided at the block-level grill-me (AR 431, AR 432 (re RA-164, RI-72, OI-234); DA rev 139 (PF-55, AR 461, AR 464))
  localparam int CCV_PCA_PLACES = 31;

  // Warp contexts the core holds, resident and parked: the width of every per-warp mask (kill_warp_mask, ccv_rau_syu_alloc's warp_mask). One name, so a mask sized by it cannot miss a residency tier added later. Equal to CCV_W_LANE_MASK today by coincidence only (A-12).  Derived: = CCV_TIER1_WARPS + CCV_PARKED_WARPS.
  // decided at the block-level grill-me (arch open A-23 (2026-09-27))
  localparam int CCV_WARP_CONTEXTS = 32;

  // Instructions fetched per warp per cycle, all 4 tier-1 warps in parallel.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_FETCH_PER_WARP = 2;

  // Rename and retire width, four uops a cycle. It never meant four ALU ops: 32 lanes x 32 bits is the 1024-bit datapath, so a full-width lane op takes the whole lane array for a cycle (OI-28). Issue is per resource, CCV_ISSUE_RESOURCES slots on ccv_ooe_rcu_issue.
  // decided at the block-level grill-me (grill-me 2026-09-23; reread by Daniel's response OI-28 (2026-10-08))
  localparam int CCV_ISSUE_WIDTH = 4;

  // 8-bit sections per lane, with joinable boundaries: a full-width op gangs all four, and narrow ops co-issue only in disjoint sections (one at 32 bits, two at 16, four at 8). The PRF is CCV_SECTIONS banks, each 256 bits a row, and a register name is a row plus a position.
  // decided at the block-level grill-me (Daniel's response OI-28 (2026-10-08); change doc 'Interface spec changes -- sectioned lanes')
  localparam int CCV_SECTIONS = 4;

  // MIU's AGU pipes, P0-P3: a memop's footprint is four pipes at 32 bits, two at 16 and one at 8, so the port sustains one full-width memop or four 8-bit ones. Matching CCV_SECTIONS is what keeps the memop operand-read budget the same at every width (CCV_PRF_MEMOP_READ_BITS).
  // decided at the block-level grill-me (AR's response OI-33 (2026-10-08))
  localparam int CCV_MIU_PIPES = 4;

  // Slots on ccv_ooe_rcu_issue, one per select resource, in this order: the lane sections S0-S3, the MIU pipes P0-P3, and the RCU unit R. An op takes its lowest resource's slot and marks the rest of its footprint continuation.  Derived: = CCV_SECTIONS + CCV_MIU_PIPES + 1.
  // decided at the block-level grill-me (change doc 'Interface spec changes -- sectioned lanes' (2026-10-08); OI-31, OI-33)
  localparam int CCV_ISSUE_RESOURCES = 9;

  // The slot of ccv_ooe_rcu_issue that the RCU unit R issues on, the last of CCV_ISSUE_RESOURCES. R alone carries lead_rpsrc, imm's copy, and its source rows only in lead_phys_src and lead_phys_src2 (RA-43, RA's rev 109 (b)); the guard lead rides every slot since RA's rev 108.  Derived: = CCV_SECTIONS + CCV_MIU_PIPES.
  // decided at the block-level grill-me (RA-31 (OA's rev 307, AR's rev 267))
  localparam int CCV_ISSUE_SLOT_R = 8;

  // A register's position in its row, the section its lowest byte sits in: a 32-bit register at 0, a 16-bit one at 0 or 2, an 8-bit one anywhere. A register name is a row (CCV_P_W_PHYS_REG) plus this; the zero register is valid at any position.  Derived: = clog2(CCV_SECTIONS).
  // decided at the block-level grill-me (Daniel's response OI-29 (2026-10-08))
  localparam int CCV_W_PHYS_POS = 2;

  // PRF read bandwidth for memop operands, a budget line kept as a check: base, index and store data, three full rows for one 32-bit memop or three slices each for four 8-bit ones, the same at every width. The requirement fails if the pipes and sections stop matching. Memop reads never use a lane port, or memory serialises with ALU work.  Derived: = 3 * CCV_WARP_LANES * CCV_W_LANE_DATA.  Requires: CCV_MIU_PIPES * 3 * (CCV_WARP_LANES * CCV_W_LANE_DATA // CCV_SECTIONS) == CCV_PRF_MEMOP_READ_BITS.
  // decided at the block-level grill-me (change doc 'Interface spec changes -- sectioned lanes' (2026-10-08); AR-12)
  localparam int CCV_PRF_MEMOP_READ_BITS = 3072;

  // PRF read bandwidth into R, RCU's own unit, a budget line (RA-16 (d)): three full rows of CCV_WARP_LANES x CCV_W_LANE_DATA bits a cycle for R's operand reads, beside the lanes' ports and the memops' (CCV_L_PRF_LANE_READ_BITS, CCV_PRF_MEMOP_READ_BITS).  Derived: = 3 * CCV_WARP_LANES * CCV_W_LANE_DATA.
  // decided at the block-level grill-me (RA-16 (d); AR's revs 263 and 265, TI's rev 284)
  localparam int CCV_PRF_RCU_READ_BITS = 3072;

  // One ROB per tier-1 warp.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_ROB_INSTANCES = 4;

  // Retire per ROB per cycle. 8 peak against 4-wide issue.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_RETIRE_PER_ROB = 2;

  // Address generation pipes in MIU, sized for 8-bit coalescing.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_AGU_PIPES = 4;

  // TLB translations per cycle on the hit path, no page split.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_TLB_XLAT_PER_CYCLE = 4;

  // L1 data banks, each a half-rate 1RW SRAM (DA rev 123), 64 KiB each at 512 KiB: four lookups a cycle need at least 8. A lookup's bank is its line address's low clog2(CCV_DCU_BANKS) bits, [9:7] at 8, which are the set index's low bits, so ccv_miu_dcu_req's lead_set_index carries it and no bank field is sent (AR 364). Both counts are powers of two and the banks no more than the sets. MA-4's L1-hit eligibility refuses a group whose leaders' lookups meet in one bank.  Requires: (CCV_DCU_BANKS <= CCV_DCU_SETS) * (2 ** clog2(CCV_DCU_BANKS) == CCV_DCU_BANKS) * (2 ** clog2(CCV_DCU_SETS) == CCV_DCU_SETS) == 1.
  // decided at the block-level grill-me (AR 364, MA-16 (MA rev 68; DA rev 123))
  localparam int CCV_DCU_BANKS = 8;

  // Data bits of one L1 SECDED code word: (137,128) words, since MACRO-1 caps an SRAM word at 137 bits and fails two (72,64) words at 144 (AR 404 (1)). A slot's read_data on ccv_dcu_miu_rsp is CCV_W_DATA / this many code words, each a whole number of bytes.  Requires: (CCV_DCU_ECC_K >= 3) * ((CCV_W_DATA // CCV_DCU_ECC_K) * CCV_DCU_ECC_K == CCV_W_DATA) * ((CCV_DCU_ECC_K // 8) * 8 == CCV_DCU_ECC_K) == 1.
  // decided at the block-level grill-me (MA-29 (MA rev 151), AR 404 (AR rev 408); MACRO-1 (DA, 2026-11-17))
  localparam int CCV_DCU_ECC_K = 128;

  // ccv_dcu_miu_rsp's check_bits a slot: (CCV_W_DATA / CCV_DCU_ECC_K) x R(K), R(k) = clog2(k + clog2(k) + 1) + 1 check bits a code word (SEC plus the overall parity), 9 at K = 128, 72 a slot (MA-29, AR 404; AR 401's 128 retired).  Derived: = (CCV_W_DATA // CCV_DCU_ECC_K) * (clog2(CCV_DCU_ECC_K + clog2(CCV_DCU_ECC_K) + 1) + 1).
  // decided at the block-level grill-me (MA-29, AR 404)
  localparam int CCV_DCU_ECC_CHECK_W = 72;

  // DCU prefetcher's stream table entries (hardware). The STREAMS_USED register (ccv_cru_dcu_cfg) limits the streams in use, up to this.
  // decided at the block-level grill-me (PF-62 adopted, DA rev 144; MA-72 (MA rev 523), AR 511)
  localparam int CCV_DCU_PF_STREAMS = 32;

  // DCU prefetcher's candidate queue per bank (hardware). The QUEUE_USED register (ccv_cru_dcu_cfg) limits the entries in use, up to this.  Requires: CCV_DCU_PF_QUEUE >= 1.
  // decided at the block-level grill-me (PF-62 adopted, DA rev 144; MA-72 (MA rev 523), AR 511)
  localparam int CCV_DCU_PF_QUEUE = 4;

  // lambda, the slot-guarantee level's path: DCU's flop, the link's repeater stages, MIU's boundary flop (MIU flops it before any enable, CG-5). The level runs beside ccv_dcu_miu_rsp, so it takes that link's stages; abutted today, so 2. Read from links.json so a stage added there moves every bound below rather than passing them silently (AR 499 (2a)); the level's wiring (TI, next) is staged with that link. MA-67 counted 3, a stage of slack.  Derived: = 2 + link_n('dcu_miu_rsp').
  // decided at the block-level grill-me (MA-67 (1), AR 499 (2a), MA rev 419 (2a))
  localparam int CCV_LAT_SLOT_GUAR = 2;

  // Miss buffers (MSHRs) in each L1 bank: dcu_mshr is CCV_DCU_BANKS instances of this many entries, a miss's DCU -> MLC req_id {bank, entry} (MA-34; DCU tab rev 147). With 8 banks, 128 lines in flight at the DRAM latency (Daniel's option B, DA rev 136, over 64 and 192).  Requires: CCV_DCU_MSHR_PER_BANK >= 1.
  // decided at the block-level grill-me (MA-34 (Daniel's option B, DA rev 136; MA-31, AR 419))
  localparam int CCV_DCU_MSHR_PER_BANK = 16;

  // Lines DCU holds in flight to MLC, all banks: CCV_DCU_BANKS x CCV_DCU_MSHR_PER_BANK, inside the DCU -> MLC req_id space (MA-34).  Derived: = CCV_DCU_BANKS * CCV_DCU_MSHR_PER_BANK.  Requires: CCV_DCU_MSHR <= 2 ** CCV_P_W_REQ_DCU_MLC.
  // decided at the block-level grill-me (MA-34 (Daniel's option B, DA rev 136; MA-31, AR 419))
  localparam int CCV_DCU_MSHR = 128;

  // MIU's ids for ccv_miu_dcu_req, the accesses it holds outstanding at DCU (MA-34; MIU tab rev 236): every line DCU can have in flight to MLC plus four cycles of lookups at full rate, inside the req_id space. MIU's return state holds one entry per id.  Requires: (CCV_MIU_DCU_IDS <= 2 ** CCV_P_W_REQ_MIU_DCU) * (CCV_MIU_DCU_IDS >= CCV_DCU_MSHR + 4 * CCV_DCACHE_LOOKUPS) == 1.
  // decided at the block-level grill-me (MA-34 (Daniel's option B, DA rev 136; MA-31, AR 419))
  localparam int CCV_MIU_DCU_IDS = 160;

  // Memops MIU tracks in flight between issue and completion, each with a record (bin miu_memop_rec_full when all are taken; MA-34, AR 419 (2)). Since DA rev 137 (MA-50; amended by MA-54, MA rev 313, MI-84) a missed load's queue entry, and its ccv_ooe_miu_memop credit, frees once every line is sent to DCU and its last pass is past A2 (a record's at its last launch + 2, a non-record one-line miss's at its L1-contract cycle + 1), so the records, not the credits, hold a miss's outstanding lines for the memory latency: 80 (MA-50), covering the 79 lines in flight OA 557 measured at the PF-55 point (MA-49). CCV_MIU_PIPES stays 4: the AGU pipes are not the in-flight limit. It stays 8 until MI's miu_rec RTL and bench are built for 80 (MA-50, DA rev 137; TI-674): miu_rec sizes its record vectors by it, and its bench does not build at 80. MI raises it with that change.  Requires: CCV_MIU_MEMOPS_INFLIGHT >= CCV_MIU_PIPES.
  // decided at the block-level grill-me (MA-34 (Daniel's option B, DA rev 136; MA-31, AR 419); MA-50 (DA rev 137, PF-55 option B; TI-652): 8 -> 80)
  localparam int CCV_MIU_MEMOPS_INFLIGHT = 8;

  // Scratchpad capacity, 128 KB.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_SPM_BYTES = 131072;

  // Scratchpad banks, 32 x 32 bits. Bank conflicts are a first-order GEMM effect, which is why the scratchpad is a design block rather than testbench. Each bank is one ccv_common_rf_1r1w of 1024 x 32 (4 KiB; AR 371, DA rev 124): full rate, a read and a write a cycle, no SECDED (CCV_LAT_SPM_BASE stays 2) and no byte enables. A sub-word write (a byte, a halfword, or a lane mask that splits a word) reads the word on the read port and writes the merge on the write port the next cycle, so it takes that bank's read slot, which the resolver gives no read pass that cycle (a bank conflict, in conflict_serialization); a whole-word write goes straight through. Fallback if the 1024-word read launch is too deep: 2 x 512-word RFs a bank.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_SPM_BANKS = 32;

  // Barrier table entries, 4 x 16, epoch-tagged. A §7 formal target.
  // settled by the ISA -- not a knob (ISA v1.6 §3, Format E -- 6-bit barrier ID)
  localparam int CCV_BARRIER_ENTRIES = 64;

  // Up to 4 cores per MLC. Present from day one rather than added when a second core appears, because adding a struct field later regenerates every typedef, header, harness and checker at that boundary.
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_CORE_ID_BITS = 2;

  // A place in PCA's parked array: RAU allocates one from a free list of CCV_PCA_PLACES on a demotion and names it on ccv_rau_pca_mig both ways, so PCA stores by place, not by warp, and holds no table. It replaces CCV_L_W_PCA_BANK's bank_select, which reached only RCU and FET, neither of which stores anything.  Derived: = clog2(CCV_PCA_PLACES).
  // decided at the block-level grill-me (AR's response TI-24 (1) (2026-10-21); AR 431)
  localparam int CCV_W_PCA_PLACE = 5;

  // Every PC of a warp lies in one aligned window of 2^CCV_W_PC_WINDOW bytes, so a warp's lanes share the PC's bits above it and FET holds only the bits below per lane (IS-17's per-lane PCs).
  // decided at the block-level grill-me (ISA v1.8 section 3 (Format E, F-FETCH); DA's response IS-17 (2026-10-21))
  localparam int CCV_W_PC_WINDOW = 32;

  // A kernel's code image is at most 2^CCV_W_CODE_IMAGE bytes and lies in one aligned block of that size, so every PC of its warps shares the bits above it, and a ret, indirect or relative target outside the block raises F-FETCH at the target PC (ISA section 12.3). FET's per-lane PC and the parked-PC and migration widths derive from it as FA names them (AR 534); RAU's launch check reads it (WA). It may grow to CCV_W_PC_WINDOW.  Requires: CCV_W_PC_WINDOW >= CCV_W_CODE_IMAGE.
  // settled by the ISA -- not a knob (IS-29 (Daniel: "Approve both, make the cap width a parameter"; DA .154302), AR 534, AR 584; ISA v1.9 section 12.3 (O-98))
  localparam int CCV_W_CODE_IMAGE = 24;

  // One lane's PC in FET's divergence state: its bits within the warp's window, less bit 0, which is always 0 (instructions are 16-bit aligned). FET holds one per lane, so a divergent branch never waits for a free group, and groups are the lanes with equal PCs. Replaces CCV_L_PC_GROUPS.  Derived: = CCV_W_PC_WINDOW - 1.
  // decided at the block-level grill-me (DA's response IS-17 (2026-10-21))
  localparam int CCV_W_LANE_PC = 31;

  // The PC bits above the warp's window, shared by all its lanes.  Derived: = CCV_ADDR_BITS - CCV_W_PC_WINDOW.
  // decided at the block-level grill-me (DA's response IS-17 (2026-10-21))
  localparam int CCV_W_PC_UPPER = 16;

  // FET's rotating lane pointer for the fairness rule, which migrates with the warp's PCs.  Derived: = clog2(CCV_WARP_LANES).
  // decided at the block-level grill-me (DA's response IS-17 (2026-10-21))
  localparam int CCV_W_FAIR_PTR = 5;

  // A lane index, or a lane count less one: ccv_rau_syu_alloc's last_lanes.  Derived: = clog2(CCV_WARP_LANES).
  // decided at the block-level grill-me (TI-40 (AR's rev 161))
  localparam int CCV_W_LANE_IDX = 5;

  // bar.init's expected arrival count, 1 to 1023 (0, every live lane): ccv_ooe_syu_bar's init_count overlay on a kind-7 report.
  // settled by the ISA -- not a knob (ISA v1.9 section 3, Format E bar.init (O-74, IS-22); TI-862 (9))
  localparam int CCV_W_BAR_INIT_COUNT = 10;

  // A timed or monitored wait's relative cycle count (ccv_ooe_syu_bar's wait_count overlay, ccv_syu_cru_wait's wait_count; TI-802): the ISA operand, read from the lowest executing lane.
  // decided at the block-level grill-me (O-97 (IS re:AR-515; ISA section 5.12): nanowait's and mwait's operand is an unsigned 32-bit relative cycle count)
  localparam int CCV_W_WAIT_COUNT = 32;

  // Migration transfer, each way, one 1024-bit row per cycle: the 16 GPR rows plus ceil(CCV_W_PRED_STATE / CCV_W_DATA) rows of predicate state, one. Derived, not chosen (arch open A-22): if the predicate state ever grows past a row this follows, refused by tools/gen-params.py until it does. It was 16, counting GPRs only, while the channel carried the predicate state beside every row (A-1). At one swap per ~125 cycles this uses the single migration path at about 27 percent.  Derived: = CCV_GPRS + cdiv(CCV_W_PRED_STATE, CCV_W_DATA).
  // decided at the block-level grill-me (grill-me 2026-09-23)
  localparam int CCV_MIGRATION_CYCLES = 17;

  // Migration row index on ccv_rcu_pca_mig / ccv_pca_rcu_mig: rows 0-15 GPRs, row 16 the predicate state alone (CCV_W_PRED_STATE, 128 bits; PCA spec rev 17, AR-25): divergence state migrates through FET. Sized by the row count, so it widens when CCV_MIGRATION_CYCLES does.  Derived: = clog2(CCV_MIGRATION_CYCLES).
  // decided at the block-level grill-me (arch opens A-1, A-22 (2026-09-27))
  localparam int CCV_W_MIG_ROW = 5;

  // One beat of FET's divergence-state migration, ccv_fet_pca_mig and ccv_pca_fet_mig's mig_beat: the width of a row of PCA's divergence rf (five rf of 28 x 212), so a beat is one rf write or read. It saves about 850 wires each way at FET's PCA edge against the whole state in one transfer (FA-8).
  // decided at the block-level grill-me (AR 529 (2); FA-8, WA rev 199)
  localparam int CCV_W_MIG_BEAT = 212;

  // ccv_fet_pca_mig and ccv_pca_fet_mig's mig_beat_idx: the beat's position, 0 to CCV_FET_MIG_BEATS - 1, checked by the receiver, never used to steer (WA rev 199). Fixed at WA's 3 bits rather than derived, so a beat count of 5 or 4 keeps one layout; CCV_FET_MIG_BEATS requires it holds the count.
  // decided at the block-level grill-me (WA rev 199 (a 3-bit beat index); TI-917)
  localparam int CCV_W_FET_MIG_BEAT_IDX = 3;

  // A warp's migrated predicate state: its 4 architectural predicates of one bit per lane. It was CCV_L_W_PRED_STATE = 1024, preliminary, sized for a reconvergence stack as well; FET now owns divergence (checkpoints and min-PC reconvergence, no stack) and the PC groups migrate through FET, so RCU migrates only the predicates (A-50). One migration row.  Derived: = CCV_PREDS * CCV_W_LANE_MASK.
  // decided at the block-level grill-me (OOE Stage 4 session (2026-10-02), interface change set; arch open A-50)
  localparam int CCV_W_PRED_STATE = 128;

  // Normalized gate delays of combinational logic between two flops in one cycle: NAND equivalents, measured by logical effort. The flop's own clock-to-Q and setup are outside it (Daniel, 2026-10-17): every depth here is measured with the flops cut out, so the whole 25 is logic. The unit is voltage invariant, so 25 is the budget at every corner, with no separate Vmin derate (Q-7, closed by Daniel 2026-10-08). A path that crosses a module boundary is budgeted per port (CCV_NGD_PORT) and timed whole on the assembled block (tools/check-ngd.py).
  // physical target, not a structure size (§2 -- ~1.5 GHz at Vmin 0.55 V on an N3E-class process)
  localparam int CCV_NGD_BUDGET = 25;

  // Default logic budget on each side of a module port, floor(CCV_NGD_BUDGET / 2), so a path between two modules' flops fits CCV_NGD_BUDGET without anyone having planned it: an output is reached within CCV_NGD_PORT of its module's flops, and an input, arriving at CCV_NGD_BUDGET - CCV_NGD_PORT, reaches its module's flops within the rest. The halves hold because no module has logic on a path from an input to an output, nor a parent between its children (NGD-5): every path between two modules' flops crosses one port, in two segments. A port over this one needs explicit budgets; those come from the architect, in the module's <module>.ngd.json beside its RTL, and must converge, each driver's required time no later than its receiver's arrival, which the assembled block checks from those files. tools/check-ngd.py measures every module at its units' parameters.  Derived: = CCV_NGD_BUDGET // 2.
  // physical target, not a structure size (Daniel, 2026-10-17 (module port budgets; floor of half the stage, and nothing straight through a module, 2026-10-18))
  localparam int CCV_NGD_PORT = 12;

  // Logic depth an inner helper (a combinational module declared inner in its <module>.ngd.json, timed as its parent's logic) is held to, input to output, while no module instantiates it: floor(2 * CCV_NGD_BUDGET / 3). Inside a parent its logic is the parent's and the stage applies; alone, the whole stage would be optimistic, since the parent's own logic will share it. tools/check-ngd.py, NGD-6.  Derived: = 2 * CCV_NGD_BUDGET // 3.
  // physical target, not a structure size (Daniel, 2026-10-19 (an inner helper no module instantiates yet: floor(2 * 25 / 3), not the full stage))
  localparam int CCV_NGD_INNER = 16;

  // Margin, in NGD, added to a one-hot decode of the address to make a 1RW SRAM's address setup: its addr pin, and ce and we, which qualify the word lines, must arrive by CCV_NGD_BUDGET - (decode(D) + this). decode(D) is the depth tools/check-ngd.py measures for a one-hot decode of $clog2(D) bits to D lines, fanout term included (NGD-8).  Requires: CCV_NGD_SRAM_ADDR_MARGIN < CCV_NGD_BUDGET.
  // physical target, not a structure size (Daniel, 2026-11-17 (hard macro pin timing; docs/rtl-coding-style.md, "Hard macros"))
  localparam int CCV_NGD_SRAM_ADDR_MARGIN = 6;

  // Margin, in NGD, added to a one-hot decode of the address to make a register file's address setup, read (raddr, re) and write (waddr, we) alike: those pins must arrive by CCV_NGD_BUDGET - (decode(D) + this). tools/check-ngd.py, NGD-8.  Requires: CCV_NGD_RF_ADDR_MARGIN < CCV_NGD_BUDGET.
  // physical target, not a structure size (Daniel, 2026-11-17 (hard macro pin timing; docs/rtl-coding-style.md, "Hard macros"))
  localparam int CCV_NGD_RF_ADDR_MARGIN = 4;

  // Setup, in NGD, of a 1RW SRAM's write data (wdata; an SRAM has no byte mask): it must arrive by CCV_NGD_BUDGET - this. tools/check-ngd.py, NGD-8.  Requires: CCV_NGD_SRAM_DATA_SETUP < CCV_NGD_BUDGET.
  // physical target, not a structure size (Daniel, 2026-11-17 (hard macro pin timing; docs/rtl-coding-style.md, "Hard macros"))
  localparam int CCV_NGD_SRAM_DATA_SETUP = 8;

  // Setup, in NGD, of a register file's write data and, on the _be one, its byte mask (wdata, wmask): they must arrive by CCV_NGD_BUDGET - this. tools/check-ngd.py, NGD-8.  Requires: CCV_NGD_RF_DATA_SETUP < CCV_NGD_BUDGET.
  // physical target, not a structure size (Daniel, 2026-11-17 (hard macro pin timing; docs/rtl-coding-style.md, "Hard macros"))
  localparam int CCV_NGD_RF_DATA_SETUP = 6;

  // How much faster a macro's dynamic read mux is than a static one, in percent: a macro's read data launches at mux(W, D) * 100 / this plus its read guardband, where mux(W, D) is the depth tools/check-ngd.py measures for a static combinational D:1 read mux W bits wide, fanout term included (NGD-8). 150 is the 1.5x Daniel set.  Requires: CCV_NGD_MACRO_READ_DYN_PCT >= 100.
  // physical target, not a structure size (Daniel, 2026-11-17 (hard macro pin timing; docs/rtl-coding-style.md, "Hard macros"))
  localparam int CCV_NGD_MACRO_READ_DYN_PCT = 150;

  // Guardband, in NGD, added to a 1RW SRAM's read mux (CCV_NGD_MACRO_READ_DYN_PCT) to give its rdata's clock-to-out: logic after rdata starts there. tools/check-ngd.py, NGD-8.  Requires: CCV_NGD_SRAM_READ_GUARD < CCV_NGD_BUDGET.
  // physical target, not a structure size (Daniel, 2026-11-17 (hard macro pin timing; docs/rtl-coding-style.md, "Hard macros"))
  localparam int CCV_NGD_SRAM_READ_GUARD = 6;

  // Guardband, in NGD, added to a register file's read mux (CCV_NGD_MACRO_READ_DYN_PCT) to give its rdata's clock-to-out: logic after rdata starts there. tools/check-ngd.py, NGD-8.  Requires: CCV_NGD_RF_READ_GUARD < CCV_NGD_BUDGET.
  // physical target, not a structure size (Daniel, 2026-11-17 (hard macro pin timing; docs/rtl-coding-style.md, "Hard macros"))
  localparam int CCV_NGD_RF_READ_GUARD = 4;

  // A register-file macro's area per bit (ccv_common_rf_1r1w, ccv_common_rf_1r1w_be), in percent of a 1RW SRAM's (ccv_common_sram_1rw), each at its most efficient, largest legal size (CCV_MACRO_RF_MAX_BYTES, CCV_MACRO_SRAM_MAX_BYTES; Daniel, 2026-11-17): the weight any area count of the arrays gives it, before CCV_MACRO_SIZE_PENALTY_PCT's size penalty. docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_AREA_RF_PCT >= 100.
  // physical target, not a structure size (Daniel, 2026-11-16 (DA tab rev 123, MA-16: a register file is 3 times an SRAM's area per bit))
  localparam int CCV_MACRO_AREA_RF_PCT = 300;

  // A flop's area, in percent of a register-file macro's per bit (ccv_common_rf_1r1w, at its most efficient size; CCV_MACRO_AREA_RF_PCT prices that bit against an SRAM's): the weight any area count of the arrays gives a flop. It prices the choice between flops and a register file; the choice itself stays with CCV_MACRO_RF_MIN_BYTES (AR-565).  Requires: CCV_MACRO_AREA_FLOP_PCT >= 100.
  // physical target, not a structure size (Daniel (DA tab; AR-565): a flop is 3 times a register-file bit)
  localparam int CCV_MACRO_AREA_FLOP_PCT = 300;

  // Byte enables' area, in percent of the register file without them, both at the largest legal size (Daniel, 2026-11-17): ccv_common_rf_1r1w_be's area per bit is CCV_MACRO_AREA_RF_PCT * this / 100 of an SRAM's (4.5 times at 300 and 150). Only a register file has byte enables; an SRAM writes whole words (Daniel, 2026-11-17). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_AREA_BYTE_EN_PCT >= 100.
  // physical target, not a structure size (Daniel, 2026-11-17 (byte enables on a register file only, at 1.5 times its area))
  localparam int CCV_MACRO_AREA_BYTE_EN_PCT = 150;

  // The smallest register file (ccv_common_rf_1r1w and _be) one instance may be, in bytes, W x D / 8, the bound itself allowed: anything smaller belongs in flops. tools/check-ngd.py, MACRO-1; outside the range an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_RF_MIN_BYTES >= 1.
  // physical target, not a structure size (Daniel, 2026-11-17 (array size limits per macro instance, a waiver outside them))
  localparam int CCV_MACRO_RF_MIN_BYTES = 512;

  // The largest register file one instance may be, in bytes (8 KiB), the bound itself allowed. tools/check-ngd.py, MACRO-1; outside the range an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_RF_MAX_BYTES > CCV_MACRO_RF_MIN_BYTES.
  // physical target, not a structure size (Daniel, 2026-11-17 (array size limits per macro instance, a waiver outside them))
  localparam int CCV_MACRO_RF_MAX_BYTES = 8192;

  // The smallest 1RW SRAM (ccv_common_sram_1rw) one instance may be, in bytes, W x D / 8 (4 KiB), the bound itself allowed. tools/check-ngd.py, MACRO-1; outside the range an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_SRAM_MIN_BYTES >= 1.
  // physical target, not a structure size (Daniel, 2026-11-17 (array size limits per macro instance, a waiver outside them))
  localparam int CCV_MACRO_SRAM_MIN_BYTES = 4096;

  // The largest 1RW SRAM one instance may be, in bytes (32 KiB), the bound itself allowed. tools/check-ngd.py, MACRO-1; outside the range an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_SRAM_MAX_BYTES > CCV_MACRO_SRAM_MIN_BYTES.
  // physical target, not a structure size (Daniel, 2026-11-17 (array size limits per macro instance, a waiver outside them))
  localparam int CCV_MACRO_SRAM_MAX_BYTES = 32768;

  // The most data one BIST broadcast group may hold, in bytes (32 KiB), the bound itself allowed: the hard-macro instances of a block that share one BIST broadcast connection (BIST_GROUP, the same number above 0), counted on their data bits before ECC, the spare row and the spare column (a 512 x 512 SRAM with (72,64) is 32 KiB). Groups run in parallel. tools/check-ngd.py, MACRO-3. docs/rtl-coding-style.md, "Array test and repair".  Requires: CCV_MACRO_BIST_GROUP_MAX_BYTES >= CCV_MACRO_SRAM_MAX_BYTES.
  // physical target, not a structure size (Daniel, 2026-11-17 (DA rulings TI-474 to TI-476: BIST broadcast groups of up to 32 KiB logical, groups run in parallel))
  localparam int CCV_MACRO_BIST_GROUP_MAX_BYTES = 32768;

  // An array macro instance holding more data than this, in bytes, has a spare column and its repair mux besides its spare row (ccv_common_sram_1rw's COL_REPAIR, its data bits before ECC: DATA_W x D / 8). No register file is over it (CCV_MACRO_RF_MAX_BYTES), so none has one. docs/rtl-coding-style.md, "Array test and repair".  Requires: CCV_MACRO_COL_REPAIR_BYTES >= CCV_MACRO_RF_MAX_BYTES.
  // physical target, not a structure size (Daniel, 2026-11-17 (DA rulings TI-474 to TI-476: column repair for arrays over 8 KiB))
  localparam int CCV_MACRO_COL_REPAIR_BYTES = 8192;

  // The widest data word one 1RW SRAM (ccv_common_sram_1rw) instance may hold, in bits, before its SECDED check bits (every SRAM has them; TI-474 (6)): the macro's own W may be this plus those, CCV_MACRO_SRAM_MAX_W, the bound allowed. tools/check-ngd.py, MACRO-1; outside it an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_SRAM_MAX_DATA_W >= 8.
  // physical target, not a structure size (Daniel, 2026-11-17 (array shape limits per macro instance, set by layout: dimensions that can be repeated over top; a waiver outside them))
  localparam int CCV_MACRO_SRAM_MAX_DATA_W = 128;

  // The widest word, in bits, one 1RW SRAM instance may be (its W): CCV_MACRO_SRAM_MAX_DATA_W and its SECDED check bits, the Hamming bits r (the least with 2^r >= data + r + 1) and one overall parity, 128 + 9. tools/check-ngd.py, MACRO-1; outside it an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Derived: = CCV_MACRO_SRAM_MAX_DATA_W + clog2(CCV_MACRO_SRAM_MAX_DATA_W + clog2(CCV_MACRO_SRAM_MAX_DATA_W) + 1) + 1.
  // physical target, not a structure size (Daniel, 2026-11-17 (array shape limits per macro instance, set by layout: dimensions that can be repeated over top; a waiver outside them))
  localparam int CCV_MACRO_SRAM_MAX_W = 137;

  // The most words (D) one 1RW SRAM instance may hold, the bound allowed. tools/check-ngd.py, MACRO-1; outside it an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_SRAM_MAX_WORDS >= 1.
  // physical target, not a structure size (Daniel, 2026-11-17 (array shape limits per macro instance, set by layout: dimensions that can be repeated over top; a waiver outside them))
  localparam int CCV_MACRO_SRAM_MAX_WORDS = 4096;

  // The widest word, in bits, one register-file instance (ccv_common_rf_1r1w, _be) may be (its W), the bound allowed. A register file carries no ECC (TI-474 (6) asks it of SRAMs). tools/check-ngd.py, MACRO-1; outside it an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_RF_MAX_W >= 8.
  // physical target, not a structure size (Daniel, 2026-11-17 (array shape limits per macro instance, set by layout: dimensions that can be repeated over top; a waiver outside them))
  localparam int CCV_MACRO_RF_MAX_W = 256;

  // The most words (D) one register-file instance may hold, the bound allowed. tools/check-ngd.py, MACRO-1; outside it an instance needs a waiver with its justification (rtl/macro-waivers.json). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_RF_MAX_WORDS >= 1.
  // physical target, not a structure size (Daniel, 2026-11-17 (array shape limits per macro instance, set by layout: dimensions that can be repeated over top; a waiver outside them))
  localparam int CCV_MACRO_RF_MAX_WORDS = 1024;

  // Power and area per bit of a hard-macro instance over the most efficient one of its type, in percent: 0 at the type's largest legal size (CCV_MACRO_RF_MAX_BYTES, CCV_MACRO_SRAM_MAX_BYTES), this at its smallest (the _MIN_BYTES), linear in bytes between; below the smallest (a waived instance) the line continues, above the largest it stays 0. It multiplies the type's own weight (CCV_MACRO_AREA_RF_PCT, CCV_MACRO_AREA_BYTE_EN_PCT). tools/check-ngd.py reports it per instance (MACRO-1). docs/rtl-coding-style.md, "Hard macros".  Requires: CCV_MACRO_SIZE_PENALTY_PCT >= 0.
  // physical target, not a structure size (Daniel, 2026-11-17 (array efficiency: best at a macro type's largest legal size, falling linearly to a 20 percent penalty at its smallest))
  localparam int CCV_MACRO_SIZE_PENALTY_PCT = 20;

  // Logic depth allowed into a local clock gate's enable, in NGD from the flops and inputs that feed it. An ICG's enable sets up to the rising edge at the root of its clock branch, earlier than the flops behind it, so it gets a fraction of the cycle. tools/check-cg.py measures every enable group Yosys infers (CG-2, docs/rtl-coding-style.md).  Requires: CCV_NGD_CG_EN < CCV_NGD_BUDGET.
  // physical target, not a structure size (Daniel, 2026-10-16 (local clock gating))
  localparam int CCV_NGD_CG_EN = 8;

  // Minimum dynamic clock-gating efficiency of every enable group, in percent: of the cycles its clock is enabled, the share in which its value changes. Held in each of the idle, medium and high activity scenarios; a scenario with no enabled cycle passes. tools/check-cg.py measures it (CG-3, docs/rtl-coding-style.md).  Requires: CCV_DCGE_MIN_PCT <= 100.
  // physical target, not a structure size (Daniel, 2026-10-16 (local clock gating))
  localparam int CCV_DCGE_MIN_PCT = 75;

  // The floor an array clock gate's fanout floor reaches (ccv_common_array_cg; DA 2026-11-28, TI-615): a gate clocking k macros keeps CCV_DCGE_MIN_PCT - (CCV_DCGE_MIN_PCT - this) (k - 1) / 7 percent, 75 - 25 (k - 1) / 7, for 1 <= k <= 8, and this from k = 8 on. Its DCGE is, of the edges it delivers, the share on which a hard macro it clocks has work (an access sampled, or an SRAM read's data edge). Held in each of the idle, medium and high activity scenarios, like CCV_DCGE_MIN_PCT, which flop gates keep; a scenario with no enabled edge passes. tools/check-cg.py measures it (CG-3, docs/rtl-coding-style.md, "Array clock gates: MACRO-4").  Requires: CCV_DCGE_ARRAY_MIN_PCT <= CCV_DCGE_MIN_PCT.
  // physical target, not a structure size (Daniel, 2026-11-28 (coded array clock gates, MACRO-4))
  localparam int CCV_DCGE_ARRAY_MIN_PCT = 50;

  // Fewest flops behind one logically distinct enable for it to be a clock gate. A smaller group gets no ICG, which would cost about the clock load it saves: its flops are clocked every cycle and count as ungated (CG-4, docs/rtl-coding-style.md).  Requires: CCV_CG_MIN_FLOPS >= 1.
  // physical target, not a structure size (Daniel, 2026-10-16 (local clock gating))
  localparam int CCV_CG_MIN_FLOPS = 8;

  // Share of flops that may sit outside the clock-gating rules without a waiver: an automatic waiver for small cases that would otherwise need unnatural RTL. Applied to each module, at each unit's parameters, smallest findings first and before any explicit waiver; what the modules take then counts against the same share of each block's flops, per instance over its whole hierarchy. tools/check-cg.py.  Requires: CCV_CG_BUDGET_PCT < 100.
  // physical target, not a structure size (Daniel, 2026-10-16 (local clock gating))
  localparam int CCV_CG_BUDGET_PCT = 2;

  // A module may leave fewer than this many flops outside the clock-gating rules without a waiver, whatever its size: the floor under CCV_CG_BUDGET_PCT, which gives a small module less than a flop. They still count against the block's CCV_CG_BUDGET_PCT. tools/check-cg.py.  Requires: CCV_CG_MODULE_FLOPS >= 1.
  // physical target, not a structure size (Daniel, 2026-10-17 (local clock gating))
  localparam int CCV_CG_MODULE_FLOPS = 8;

  // Warp id. 32 total warp contexts.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_WARP_ID = 5;

  // Tier-1 slot, which also selects the ROB instance.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_TIER1_ID = 2;

  // Architectural GPR index. 16 GPRs (ISA v1.6 §1).
  // settled by the ISA -- not a knob (ports spec 2026-09-23)
  localparam int CCV_W_ARCH_REG = 4;

  // Architectural predicate index. 4 predicates (ISA v1.6 §1). A separate namespace from the GPRs, with its own RAT and count, even while the width happens to be smaller.
  // settled by the ISA -- not a knob (Payload spec response (2026-09-25))
  localparam int CCV_W_ARCH_PRED = 2;

  // Memory displacement, sign-extended at the AGU. The widest memory-format offset is the 48-bit Format D's: a 48-bit instruction is its 32-bit sibling plus [47:32] (ISA v1.7 §3), so D's simm13 becomes 29 bits and D-prime's simm10 26. The 32-bit forms all fit: cas's 16-bit signed field, D's simm13, D-prime's simm10, the atomics' simm9 and base+index's simm8. Was 16, cas's field, until IS-11 found the 48-bit siblings truncated. (The compiler had declared cas's offset uimm16, which would have needed 17: compiler F-155, fixed.)
  // settled by the ISA -- not a knob (Skeleton review response (2026-09-25); IS-11 (2026-10-19))
  localparam int CCV_W_DISP = 29;

  // srd #1's %ctaid, the flat CTA index within the grid (ISA v1.6 §5.3). Dispatch state, held by RAU and shadowed in OOE, which substitutes it into srd's immediate at issue. It exactly fills CCV_P_W_IMM, so it sets that parameter's floor.
  // settled by the ISA -- not a knob (srd response (2026-09-25), Q-38)
  localparam int CCV_W_CTAID = 32;

  // A warp's index within its CTA. %ctatid is 10 bits (ISA v1.6 §5.3) and a warp is 32 lanes, so 5. srd #0's warp_base = warp_in_cta << 5 has its low five bits zero, so the lane ORs its hardwired index in without an adder.
  // settled by the ISA -- not a knob (srd response (2026-09-25), Q-38)
  localparam int CCV_W_WARP_IN_CTA = 5;

  // One bit per lane.
  // settled by the ISA -- not a knob (ports spec 2026-09-23)
  localparam int CCV_W_LANE_MASK = 32;

  // Full datapath, 32 lanes x 32 bits.
  // settled by the ISA -- not a knob (ports spec 2026-09-23)
  localparam int CCV_W_DATA = 1024;

  // Lane datapath.
  // settled by the ISA -- not a knob (ports spec 2026-09-23)
  localparam int CCV_W_LANE_DATA = 32;

  // Element width code: 32, 16, 8, 4.
  // settled by the ISA -- not a knob (ports spec 2026-09-23)
  localparam int CCV_W_CHWIDTH = 2;

  // Up to 4 cores per MLC.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_CORE_ID = 2;

  // Longest instruction form (ISA v1.6: 16/32/48).
  // settled by the ISA -- not a knob (ports spec 2026-09-23)
  localparam int CCV_W_INSTR = 48;

  // Instruction length code: three lengths.
  // settled by the ISA -- not a knob (ports spec 2026-09-23)
  localparam int CCV_W_ILEN = 2;

  // Address generation is 64-bit, though the ISA's architectural address is 48.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_VA = 64;

  // 128 KB scratchpad.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_SPM_ADDR = 17;

  // 32 banks.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_SPM_BANK = 5;

  // 4 KB per bank, 32-bit words.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_SPM_WORD = 10;

  // 64 barrier entries.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_BAR_ENTRY = 6;

  // 16 barriers per CTA.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_W_BAR_ID = 4;

  // Fault cause, the ISA's set (v1.9 §12) in its table's order: 0 none, 1 F-FETCH, 2 F-ILLEGAL, 3 F-WIDTH, 4 F-FORMAT, 5 F-ALIGN, 6 F-ADDR, 7 F-SHARED, 8 F-RO, 9 F-BARRIER (O-59), 10 F-MACHINE (O-86; AR 370: in v1 written only by CRU's machine check, core-wide, into every live context's record not yet written, its other fields not applicable); 11-15 spare. The ISA names the causes and their priority; the codes are the schema owner's. Where each is known, by v1.9 §12's stages (OI's question on IS-16): A fetch fault rides DEC's uop to the ROB (ccv_fet_dec_instr), so ccv_dec_ooe_uop carries cause: 1 F-FETCH when FET flagged the instruction, else 2 F-ILLEGAL from DEC's check (AR's response IS-16: a field, not flags). F-WIDTH, F-FORMAT and F-BARRIER (3, 4, 9) are dispatch causes that need chwidth state or the barrier count, which only OOE holds, so OOE detects them itself. The execute causes are all memory causes, F-ALIGN, F-ADDR, F-SHARED and F-RO (5 to 8), and MIU's completion carries them: cause the highest-priority cause among its faulting lanes (§12.5), address the lowest faulting lane's effective address (§12.6). No v1.9 cause originates in RCU or a lane, so neither ccv_rcu_ooe_done nor ccv_lane_rcu_res carries a fault.
  // decided at the block-level grill-me (ports spec 2026-09-23; ISA v1.9 §12 and IS-16 (2026-10-20))
  localparam int CCV_W_FAULT_CAUSE = 4;

  // Flop-to-flop round trip, abutting. TWO EVERYWHERE BY CONSTRUCTION -- flops on both sides with no exceptions, plus abutment, gives exactly this. It is not a per-interface choice, and the three values below are not independent numbers but the same number under different names. Only a non-abutting interface would differ, and none is known to be until floorplan.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_RT_ABUT = 2;

  // The reset's latency: the cycles from the core's rst_n letting go to every flop of every block and every repeater leaving reset, the same cycle everywhere (RST-2 across blocks, Q-37). One explicit depth that each block equals exactly, never a per-block choice: its own reset stages plus the reset tree's (block z, none until it exists; AR 598 (2)). 2 (AR 598): PCA, RCU and DCU each add a second reset stage of their own, and ccv_common_rpt takes the same two (RST_STAGES, passed by tools/gen-top.py; AR 600). The C++ hosts hold their blocks in reset this many cycles after rst_n, so cycle pins count from the blocks' release. tools/check-cg.py's RST-2 global holds every RTL block top and repeater kind to it.
  // decided at the block-level grill-me (AR 597 (1), AR 598 (a), AR 600, TI-961, TI-966)
  localparam int CCV_RST_LAT = 2;

  // What the endpoints add to the round trip before a credit can be spent again: the payload lands one cycle after its valid, the receiver returns the credit the cycle after that, and a credit that arrives is usable the cycle after (channel.h, credit_smoke.sv). So the credit loop is CCV_RT_ABUT + 2 = 4, not the round trip. Rescue depth and drain wait count only in-flight VALIDS and stay equal to the round trip.
  // decided at the block-level grill-me (Q-43, 2026-09-26)
  localparam int CCV_CREDIT_TURNAROUND = 2;

  // Credits held by a sender, and so the entries a receiver buffers: the CREDIT LOOP, CCV_RT_ABUT + CCV_CREDIT_TURNAROUND, so a channel runs at full bandwidth, one message per slot per cycle, at steady state. It was 2, equal to the round trip on the claim that abutting blocks are never throttled; measured, that runs every slot at half rate (Q-43, decided 2026-09-26: channels always run at full bandwidth). A repeated link's loop is 2(N + bnd_rx) longer, and its depth with it: N its stages, and bnd_rx 1 where its receiving end holds the boundary flop, a stage each way in front of a receiver that registers its own inputs and credit, as every DPI host does (AR's rev 309 (2)). Proved in tools/check-formal.sh: full rate at this depth, and not at one less.
  // decided at the block-level grill-me (Q-43, 2026-09-26)
  localparam int CCV_CREDIT_DEPTH = 4;

  // Storage a stalling receiver reserves to catch everything already in flight: the round trip plus the cycle a stall spends in the sender's interface flop (the boundary stage, rtl/phys/ccv_common_rpt.sv; proved in tools/check-formal.sh, built: no valid two cycles after a stall at the wrapper, and not one). No unwinding, no negative acknowledgement. One more payload entry per stalling receiver than the round trip alone; credits are unaffected.  Derived: = CCV_RT_ABUT + 1.
  // decided at the block-level grill-me (ports spec 2026-09-23; AR's rev 289 (re:RI-11), 2 to 3)
  localparam int CCV_RESCUE_DEPTH = 3;

  // Cycles to wait after asserting stall before nothing is in flight: the round trip plus the cycle a stall spends in the sender's interface flop (as CCV_RESCUE_DEPTH). One wait for sleep entry, chwidth change and demotion, which is what lets them share one mechanism and one proof, a cycle longer than the round trip alone.  Derived: = CCV_RT_ABUT + 1.
  // decided at the block-level grill-me (ports spec 2026-09-23; AR's rev 289 (re:RI-11), 2 to 3)
  localparam int CCV_DRAIN_WAIT = 3;

  // Wake latency: round trip plus 2. The sender's side of Q-33: a channel's wake leads valid toward a gated receiver by at least this many cycles (ccv_common_chk_wake). The receiver's side is ccv_common_clk: it registers the wake (Q-49), so a wake in cycle T opens the edge ending T + 1, and holds the gate open through T + this + 2 (WAKE_HOLD = this + 1; AR rev 343, RI-38), so a valid that follows the wake by exactly this much, and its payload a cycle later, are captured while the sleep decision's two-flop lag on quiesced catches up.
  // decided at the block-level grill-me (ports spec 2026-09-23)
  localparam int CCV_WAKE_LAT = 4;

  // The fewest cycles between two SFU-class issues to one sfu instance's lanes: each SFU op takes CCV_SFU_LANES passes, a cycle apart (RA-240), so OOE issues the next no sooner than this after the last (RA-249 (b)), and RCU checks it (issueSfu). OOE's select reads it (OI-430). 1 today, the machine with one lane per SFU; it becomes derived from CCV_SFU_LANES when the sfu block batch (TI-845, gate-scratch/TI-sfu2's 609d9e66c) lands, landed alone ahead of it for OI-431 (a).
  // decided at the block-level grill-me (OI-430, OI-431 (TI-874; RA-249 (b)))
  localparam int CCV_SFU_ISSUE_INTERVAL = 1;

  // One channel crossing with no repeater stages, from the sender launching a message to the receiver holding its payload: the valid crosses in half the round trip and the payload lands one cycle after its valid. A whole crossing is CCV_LAT_HOP + link_n(channel) + bnd_rx(channel): the repeater stages and, where the receiving end holds the boundary flop, its cycle (AR's revs 300 and 301 (re:RI-16)). Latencies that are linear in their crossings fold this into their base; a max over paths with different numbers of crossings (CCV_LAT_L1_WAKE) cannot, so it is named.  Derived: = CCV_RT_ABUT // 2 + 1.
  // decided at the block-level grill-me (channel protocol (channel.h); made explicit for A-61)
  localparam int CCV_LAT_HOP = 2;

  // A completion hint's lead: its payload lands on ccv_miu_ooe_cmpl_hint exactly this many cycles before its completion's valid on the same slot of ccv_miu_ooe_cmpl. Two, the register stages between OOE's grant and select (the ready and grant registers), so a miss completion's wake rises as early as a timed wake does (OI-45).
  // decided at the block-level grill-me (OA's response OA-23 (2026-10-21))
  localparam int CCV_LAT_CMPL_HINT = 2;

  // How many cycles a warp's last ccv_ooe_syu_bar may trail and still reach SYU before RAU's free op for its CTA, the exited report's crossing to RAU plus RAU's crossing to SYU, less the barrier report's crossing, each with its repeater stages. SYU tells CTA slots apart with no generation bit only while every report OOE sends before a warp's exited lands ahead of that free (AR 470 (3)), and SYU drops a report whose cta_slot is not live. The require fails the params if a repeater stage breaks it; AR then rules between a stage and a generation bit (AR 472 (2)). RAU's own turnaround between the exited and the free only adds margin.  Derived: = CCV_LAT_HOP + link_n('ooe_rau_status') + bnd_rx('ooe_rau_status') + CCV_LAT_HOP + link_n('rau_syu_alloc') + bnd_rx('rau_syu_alloc') - CCV_LAT_HOP - link_n('ooe_syu_bar') - bnd_rx('ooe_syu_bar').  Requires: CCV_LAT_SYU_SLOT_SLACK >= 0.
  // decided at the block-level grill-me (AR 470 (3), AR 472 (2); WA-10)
  localparam int CCV_LAT_SYU_SLOT_SLACK = 2;

  // How far a store's drain bit (ccv_miu_rau_drain) may trail and still be current at RAU when the CTA's exit lands (MA-56): from the store's arrival at MIU, its completion's crossing back to OOE plus the exit's crossing to RAU, less the bit's flop at MIU and its crossing to RAU, each with its repeater stages. The exit cannot retire before the store completes, so the path through OOE is the exit's shortest. If a repeater stage breaks it, AR rules (as AR 472 (2) for SYU).  Derived: = CCV_LAT_HOP + link_n('miu_ooe_cmpl') + bnd_rx('miu_ooe_cmpl') + CCV_LAT_HOP + link_n('ooe_rau_status') + bnd_rx('ooe_rau_status') - 1 - CCV_LAT_HOP - link_n('miu_rau_drain') - bnd_rx('miu_rau_drain').  Requires: CCV_LAT_DRAIN_SLACK >= 0.
  // decided at the block-level grill-me (MA-56, AR 475 (WA-16 (2)))
  localparam int CCV_LAT_DRAIN_SLACK = 1;

  // How many cycles FET's own release of a tier-1 slot an exit freed may trail and still land before RAU's next launch into it (WA-21 (16), AR 480): the exited report's crossing to RAU plus RAU's crossing to FET on ccv_rau_fet_launch, less the later of OOE's ccv_ooe_fet_ckpt_free and its decode-queue credit (ccv_ooe_fet_decq_credit), each with its repeater stages, all taken as sent in the cycle the exit retires. RAU's own turnaround, at least a cycle, only adds to it. The require fails the params if a repeater stage breaks it; AR then rules, as for CCV_LAT_SYU_SLOT_SLACK.  Derived: = CCV_LAT_HOP + link_n('ooe_rau_status') + bnd_rx('ooe_rau_status') + CCV_LAT_HOP + link_n('rau_fet_launch') + bnd_rx('rau_fet_launch') - max(CCV_LAT_HOP + link_n('ooe_fet_ckpt_free') + bnd_rx('ooe_fet_ckpt_free'), CCV_LAT_HOP + link_n('ooe_fet_decq_credit') + bnd_rx('ooe_fet_decq_credit')).  Requires: CCV_LAT_FET_SLOT_SLACK >= 0.
  // decided at the block-level grill-me (WA-21 (b), (16); AR 480; RAU spec rev 122, Launch (the formula TI's))
  localparam int CCV_LAT_FET_SLOT_SLACK = 2;

  // How many cycles ccv_fet_ooe_ptgt's crossing may lengthen and still write OOE's target table before the ret or register jump it predicts renames (OA 778 (3)): the instruction's crossings on ccv_fet_dec_instr and ccv_dec_ooe_uop, less the prediction's crossing, each with its repeater stages and boundary flop, less 1 so the write lands strictly first. Both leave FET's U flops in the same cycle. DEC's own time, the decode queue and rename only add to the instruction's path, so the bound holds on the crossings alone. The require fails the params if a repeater stage breaks it; OA and FA then rule.  Derived: = CCV_LAT_HOP + link_n('fet_dec_instr') + bnd_rx('fet_dec_instr') + CCV_LAT_HOP + link_n('dec_ooe_uop') + bnd_rx('dec_ooe_uop') - (CCV_LAT_HOP + link_n('fet_ooe_ptgt') + bnd_rx('fet_ooe_ptgt')) - 1.  Requires: CCV_LAT_PTGT_SLACK >= 0.
  // decided at the block-level grill-me (AR 604 (4); OA 778 (3), the ordering stated as a latency bound (the formula TI's))
  localparam int CCV_LAT_PTGT_SLACK = 1;

  // OA's: the largest K at which OOE's idle-R leaves RCU's write port free, one cycle in K (OA 590). A contract value OA moves; CCV_PCA_RESTORE_BOUND is derived from it (RA-213: S = 1, so the effective K is K).
  // decided at the block-level grill-me (OA 590 (OA-634); WA re:TI-703 (WA rev 136))
  localparam int CCV_OOE_IDLE_R_K = 4;

  // 1 selects F18's predictor: FET's model reads it in place of its CCV_FET_PRED=f18 knob. The stub never reads it. 0 until FI's model meets F18 (1)'s floors; CCV_FET_PRED_BTFN stays as the predictor for a branch the BTB misses (F18 (4)).  Requires: CCV_FET_PRED_F18 * (1 - CCV_FET_PRED_F18) == 0.
  // decided at the block-level grill-me (FA-40 (FET F18 (1)))
  localparam int CCV_FET_PRED_F18 = 0;

  // F18's prediction loop, in cycles (B).
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BP_LOOP = 3;

  // F18's prediction pipes (B).
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BP_PIPES = 2;

  // F18's predictor banks (B).
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BP_BANKS = 2;

  // Fetch-target queue depth, in fetch blocks, per slot (B).  Requires: 2 ** clog2(CCV_FET_FTQ_BLOCKS) == CCV_FET_FTQ_BLOCKS.
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_FTQ_BLOCKS = 4;

  // A fetch block, in bytes (B): a power of 2 and whole chunks.  Requires: (2 ** clog2(CCV_FET_BLOCK_BYTES) == CCV_FET_BLOCK_BYTES) * ((CCV_FET_BLOCK_BYTES // CCV_FET_CHUNK_BYTES) * CCV_FET_CHUNK_BYTES == CCV_FET_BLOCK_BYTES) == 1.
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BLOCK_BYTES = 32;

  // The L0 predictor's entries per slot (B).  Requires: 2 ** clog2(CCV_FET_L0_ENTRIES) == CCV_FET_L0_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_L0_ENTRIES = 16;

  // BTB entries, each a fetch block's window (sets are CCV_FET_BTB_WINDOWS / CCV_FET_BTB_WAYS).  Requires: (2 ** clog2(CCV_FET_BTB_WINDOWS) == CCV_FET_BTB_WINDOWS) * ((CCV_FET_BTB_WINDOWS // CCV_FET_BTB_WAYS) * CCV_FET_BTB_WAYS == CCV_FET_BTB_WINDOWS) == 1.
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BTB_WINDOWS = 1024;

  // BTB ways.
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BTB_WAYS = 4;

  // BTB tag width, in bits.
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BTB_TAG_BITS = 10;

  // Control-transfer slots per BTB entry. A target is CCV_W_CODE_IMAGE - 1 bits, as CCV_FET_CKPT_PRED_BITS' pc term.
  // decided at the block-level grill-me (FA-40 (FET F18 (3)))
  localparam int CCV_FET_BTB_CTRL_SLOTS = 2;

  // Each BTB control slot's length field: 2, 4, 6 or 8 bytes, for a call's return address and a block's end.
  // decided at the block-level grill-me (FA re:FI-28 (8) (FET F18 (3)))
  localparam int CCV_FET_BTB_LEN_BITS = 2;

  // Each BTB entry's half bit, beside its tag: a window lists its four lowest controls in up to two ways of its set, half 0 the two lowest and half 1 the next two, both read in the one set access.  Requires: CCV_FET_BTB_HALF_BITS * (1 - CCV_FET_BTB_HALF_BITS) == 0.
  // decided at the block-level grill-me (FA re:FI-30 (FET F18 (14)))
  localparam int CCV_FET_BTB_HALF_BITS = 1;

  // TAGE's base (bimodal) table entries.  Requires: 2 ** clog2(CCV_FET_TAGE_BASE_ENTRIES) == CCV_FET_TAGE_BASE_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_TAGE_BASE_ENTRIES = 4096;

  // TAGE's tagged tables; table i (from 0) uses CCV_FET_TAGE_HIST_MIN * 2^i bits of global history.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_TAGE_TABLES = 5;

  // Entries per TAGE tagged table.  Requires: 2 ** clog2(CCV_FET_TAGE_ENTRIES) == CCV_FET_TAGE_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_TAGE_ENTRIES = 2048;

  // TAGE tag width, in bits.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_TAGE_TAG_BITS = 10;

  // TAGE prediction counter width, in bits.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_TAGE_CTR_BITS = 3;

  // TAGE usefulness counter width, in bits.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_TAGE_U_BITS = 2;

  // The shortest TAGE history, in bits (table 0's).
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_TAGE_HIST_MIN = 4;

  // Global history, in bits: the longest TAGE table's history fits in it.  Requires: CCV_FET_TAGE_HIST_MIN * 2 ** (CCV_FET_TAGE_TABLES - 1) <= CCV_FET_GHIST_BITS.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_GHIST_BITS = 64;

  // Path history, in bits.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_PATH_HIST_BITS = 16;

  // Local history table entries per slot.  Requires: 2 ** clog2(CCV_FET_LHT_ENTRIES) == CCV_FET_LHT_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_LHT_ENTRIES = 256;

  // A local history, in bits.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_LHIST_BITS = 16;

  // Local pattern table entries.  Requires: 2 ** clog2(CCV_FET_LPHT_ENTRIES) == CCV_FET_LPHT_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_LPHT_ENTRIES = 8192;

  // Chooser entries (global versus local).  Requires: 2 ** clog2(CCV_FET_CHOOSER_ENTRIES) == CCV_FET_CHOOSER_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_CHOOSER_ENTRIES = 4096;

  // Return-address stack entries per slot.  Requires: 2 ** clog2(CCV_FET_RAS_ENTRIES) == CCV_FET_RAS_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)))
  localparam int CCV_FET_RAS_ENTRIES = 8;

  // Predictor update queue entries per bank (training rides on ckpt_free and the redirect).  Requires: 2 ** clog2(CCV_FET_UPDQ_ENTRIES) == CCV_FET_UPDQ_ENTRIES.
  // decided at the block-level grill-me (FA-40 (FET F18 (12)))
  localparam int CCV_FET_UPDQ_ENTRIES = 8;

  // The update duplicate filter's entries.  Requires: 2 ** clog2(CCV_FET_UPD_DEDUP) == CCV_FET_UPD_DEDUP.
  // decided at the block-level grill-me (FA-40 (FET F18 (12)))
  localparam int CCV_FET_UPD_DEDUP = 16;

  // Bits each F4 checkpoint gains for F18: global and path history, the RAS's top-of-stack pointer, valid count and top entry (a pc, CCV_W_CODE_IMAGE - 1 bits, the code image's halfwords), a local history and its table index, the lookup's provider table and its four predictions (provider, alternate, TAGE, local; FA re:FI-28 (9), (10)).  Derived: = CCV_FET_GHIST_BITS + CCV_FET_PATH_HIST_BITS + clog2(CCV_FET_RAS_ENTRIES) + clog2(CCV_FET_RAS_ENTRIES + 1) + (CCV_W_CODE_IMAGE - 1) + CCV_FET_LHIST_BITS + clog2(CCV_FET_LHT_ENTRIES) + clog2(CCV_FET_TAGE_TABLES + 1) + (2 ** CCV_FET_BTB_HALF_BITS) * CCV_FET_BTB_CTRL_SLOTS.
  // decided at the block-level grill-me (FA-40 (FET F18 (6)), FA re:FI-28 (9), (10))
  localparam int CCV_FET_CKPT_PRED_BITS = 141;

  // ccv_cru_rau_cfg's crossing less ccv_cru_rau_grid's, with their repeater stages: required equal, so no kill overtakes a grid CRU sent before it, and no grid overtakes a cfg (WA-27 (4)).  Derived: = link_n('cru_rau_cfg') + bnd_rx('cru_rau_cfg') - link_n('cru_rau_grid') - bnd_rx('cru_rau_grid').  Requires: CCV_LAT_CFG_GRID_SKEW == 0.
  // decided at the block-level grill-me (WA-27 (4), WA-20 (4))
  localparam int CCV_LAT_CFG_GRID_SKEW = 0;

  // A restore's ccv_rau_pca_mig crossing, PCA's turn (its PCs leave a cycle after the command), and ccv_pca_fet_mig's crossing, less ccv_rau_fet_mig's: required non-negative, so FET has the slot named before PCA's PCs land (WA-27 (4)).  Derived: = CCV_LAT_HOP + link_n('rau_pca_mig') + bnd_rx('rau_pca_mig') + 1 + CCV_LAT_HOP + link_n('pca_fet_mig') + bnd_rx('pca_fet_mig') - CCV_LAT_HOP - link_n('rau_fet_mig') - bnd_rx('rau_fet_mig').  Requires: CCV_LAT_FET_MIG_SLACK >= 0.
  // decided at the block-level grill-me (WA-27 (4), WA-21 (15), AR 480)
  localparam int CCV_LAT_FET_MIG_SLACK = 3;

  // The most cycles RAU sends ccv_rau_pca_mig after ccv_rau_fet_mig and ccv_rau_rcu_mig for the same migration (E14).
  // decided at the block-level grill-me (WA re:PI-14 (2) / E14; PI-19 (PCA rev 40), WA re:PI-19 (WA rev 158))
  localparam int CCV_RAU_MIG_SKEW = 2;

  // E14 on FET's path: ccv_rau_fet_mig's and ccv_fet_pca_mig's crossings, less ccv_rau_pca_mig's and CCV_RAU_MIG_SKEW, required non-negative. FET's turnaround is taken as 0, since it only adds. A demotion's state then lands at PCA no earlier than PCA takes the command, which pca_div's one landing register needs. A separate param from the RCU path's, since gen-params has max() but no min().  Derived: = 2 * CCV_LAT_HOP + link_n('rau_fet_mig') + bnd_rx('rau_fet_mig') + link_n('fet_pca_mig') + bnd_rx('fet_pca_mig') - CCV_LAT_HOP - link_n('rau_pca_mig') - bnd_rx('rau_pca_mig') - CCV_RAU_MIG_SKEW.  Requires: CCV_LAT_PCA_DIV_ORDER_SLACK >= 0.
  // decided at the block-level grill-me (PI-19 (PCA rev 40); WA re:PI-19 (WA rev 158))
  localparam int CCV_LAT_PCA_DIV_ORDER_SLACK = 0;

  // E14 on RCU's path: ccv_rau_rcu_mig's and ccv_rcu_pca_mig's crossings, less ccv_rau_pca_mig's and CCV_RAU_MIG_SKEW, required non-negative. RCU's turnaround is taken as 0, since it only adds. A demotion's first row then lands at PCA no earlier than PCA takes the command, which pca_div's one landing register needs.  Derived: = 2 * CCV_LAT_HOP + link_n('rau_rcu_mig') + bnd_rx('rau_rcu_mig') + link_n('rcu_pca_mig') + bnd_rx('rcu_pca_mig') - CCV_LAT_HOP - link_n('rau_pca_mig') - bnd_rx('rau_pca_mig') - CCV_RAU_MIG_SKEW.  Requires: CCV_LAT_PCA_ROW_ORDER_SLACK >= 0.
  // decided at the block-level grill-me (PI-19 (PCA rev 40); WA re:PI-19 (WA rev 158))
  localparam int CCV_LAT_PCA_ROW_ORDER_SLACK = 0;

  // RAU's outstanding migrations, demotions and the restore counted alike. The stub RAU's limit; its CCV_RAU_MIG_MAX environment variable overrides it for a run.  Derived: = CCV_TIER1_WARPS.
  // decided at the block-level grill-me (PI-19 (PCA rev 40); WA re:PI-19 (WA rev 158))
  localparam int CCV_RAU_MIG_MAX = 4;

  // PCA's queued commands (pca_eng's structures). With the command in its landing register, at least CCV_RAU_MIG_MAX, so pca_eng takes every command in its landing cycle under RAU's bound (WA re:PI-19, WA rev 158).  Requires: CCV_PCA_RESTORE_QUEUE + 1 >= CCV_RAU_MIG_MAX.
  // decided at the block-level grill-me (PI-19 (PCA rev 40); WA re:PI-19 (WA rev 158))
  localparam int CCV_PCA_RESTORE_QUEUE = 3;

  // Repeater stages on PCA's two row channels, required none: both PCA ends are no-flop, so RCU's credit depth on them stays CCV_CREDIT_DEPTH (WA-27 (5)).  Derived: = link_n('rcu_pca_mig') + link_n('pca_rcu_mig').  Requires: CCV_LAT_PCA_ROW_STAGES == 0.
  // decided at the block-level grill-me (WA-27 (5), WA-23 (5), RA 185)
  localparam int CCV_LAT_PCA_ROW_STAGES = 0;

  // How many cycles a ready MIU sent on ccv_miu_rau_ready before a kill's ack may still land at RAU after that ack (MA rev 374): the ready's crossing, with its repeater stages and boundary flop, less the ack's fabric, one flop. MIU's kill ack therefore waits at least max(CCV_LAT_MEMOP_KILL_FLIGHT, CCV_LAT_READY_ACK_GAP) from kill_valid (MIU's ack floor; MA rev 376), so no ready for a killed warp lands after the ack. RAU's search covers it (required below CCV_P_RAU_SEARCH_LEN).  Derived: = max(0, CCV_LAT_HOP + link_n('miu_rau_ready') + bnd_rx('miu_rau_ready') - 1).
  // decided at the block-level grill-me (MA rev 374 (re TI-700), MA rev 376)
  localparam int CCV_LAT_READY_ACK_GAP = 1;

  // Address-space id. 256 address spaces before a rollover forces a flush; with one resident context it exists to make switches cheap.
  // decided at the block-level grill-me (Payload widths pass (2026-09-25))
  localparam int CCV_W_ASID = 8;

  // Memory completion status: complete, replay, fault. `cause` carries the detail, so this stays at exactly the three outcomes.
  // decided at the block-level grill-me (Payload widths pass (2026-09-25))
  localparam int CCV_W_STATUS = 2;

  // Cache access size as a CODE -- powers of two up to a line -- not a byte count. Distinct from CCV_W_CHWIDTH, which is the architectural element width one level up.
  // decided at the block-level grill-me (Payload widths pass (2026-09-25))
  localparam int CCV_W_ACCESS_SIZE = 3;

  // Extra cycles an SPM bank conflict cost, bounded by 32 banks with headroom. A per-lane conflict bitmap belongs in a debug trace, not the datapath.
  // decided at the block-level grill-me (Payload widths pass (2026-09-25))
  localparam int CCV_W_CONFLICT_SER = 6;

  // Retire count since context restore, SATURATING. The progress guard stops caring well before 256, so this is a saturation choice rather than a true maximum.
  // decided at the block-level grill-me (Payload widths pass (2026-09-25))
  localparam int CCV_W_RETIRED_CNT = 8;

  // CSR-programmed policy value. Thresholds are tuning knobs, so they get the full CSR width rather than a tight fit.
  // decided at the block-level grill-me (Payload widths pass (2026-09-25))
  localparam int CCV_W_CSR = 32;

  // Memory space: 0 global, 1 shared. No instruction produces another: .local and .const are ld.global and st.global under compiler conventions (ISA v1.7 §5), and .const protection is MIU's address window (O-51). Was 3 bits with const and local codes until IS-11.
  // settled by the ISA -- not a knob (Payload widths pass (2026-09-25); OA's response IS-11 (2026-10-19))
  localparam int CCV_L_W_SPACE = 1;

  // A fence's ordering, in the ISA's layout: [2:0] the scope and [4:3] the ordering, the fence's [10:8] and [12:11] (ISA v1.7 §3, Format E). Meaningful only on a fence and reserved zero otherwise: no load, store or atomic carries an ordering qualifier. Was 4 bits, two of order and two of scope, until IS-11.
  // settled by the ISA -- not a knob (Payload widths pass (2026-09-25); OA's response IS-11 (2026-10-19))
  localparam int CCV_L_W_ORDERING = 5;

  // A CTA's allocated barrier count, 0 to 16, unbiased. A CTA has at most 16 barriers (ISA v1.9 O-59, PTX's named-barrier limit); IDs 16-63 are reserved and raise F-ILLEGAL at decode, and an ID at or above the count raises F-BARRIER at dispatch, in OOE. Was 7 bits for 1..64, which read the per-SM 4x16 table as a per-CTA reach.
  // settled by the ISA -- not a knob (Payload widths pass (2026-09-25); IS-16, ISA v1.9 O-59 (2026-10-20))
  localparam int CCV_L_W_BAR_COUNT = 5;

  // Page shift: 64 KiB pages (MA-2, AR rev 344, IS rev 192, MA-15; was 12, 4 KiB, preliminary), so one way of the 8-way L1, at 64 KiB or 512 KiB, fits in a page and a set index is known from the virtual address (MA-1). It sets the walker request's virtual_page and FET's code_bounds at page granularity; nothing in the ISA fixes 4 KiB (IS rev 192).
  // decided at the block-level grill-me (Payload widths pass (2026-09-25))
  localparam int CCV_L_PAGE_SHIFT = 16;

endpackage

// PLACEHOLDERS awaiting a per-block session. A module that
// references this package is KNOWN UNFINISHED -- that is the
// whole reason it is a separate package rather than a comment.
// Everything here is expected to move, and a change should be a
// one-line edit propagating through the generated typedefs, the
// checkers and the C++ model together.
package ccv_prov_pkg;

  // The occmo3 demotion rule's memop threshold: on the MLC trigger RAU demotes the triggering warp while unexited warps exceed CCV_TIER1_WARPS, or while that warp has this many MIU memops outstanding or more. OOE reports the count, saturating here, as ccv_ooe_rau_status.memops_out.
  // PROVISIONAL -- decided by: RAU per-block session, with its demotion policy
  localparam int CCV_P_RAU_MO_THRESH = 3;

  // Width of ccv_ooe_rau_status.memops_out, the warp's outstanding-memop count saturating at CCV_P_RAU_MO_THRESH.  Derived: = clog2(CCV_P_RAU_MO_THRESH + 1).
  // PROVISIONAL -- decided by: RAU per-block session, with CCV_P_RAU_MO_THRESH
  localparam int CCV_P_W_RAU_MO = 2;

  // Decode output per cycle. Sized for burst absorption ahead of OOE; expected to move once the timing model produces event traces.
  // PROVISIONAL -- decided by: Stage 4b sweep
  localparam int CCV_DECODE_WIDTH = 6;

  // D-cache lookups per cycle. It sets the rate of ccv_miu_dcu_req, ccv_dcu_miu_rsp and ccv_dcu_miu_fill_ntc (a notice promises its refill on the same response slot), each tied by rate_param, so tools/gen-interfaces.py refuses a rate that drifts from it.
  // PROVISIONAL -- decided by: Stage 4b sweep
  localparam int CCV_DCACHE_LOOKUPS = 4;

  // L1 data cache sets, a power of two (MA-15, AR rev 344): with CCV_DCU_WAYS 8 and 128-byte lines, 512 KiB, built for from the start (DA, 2026-11-15, MA 61): growing later is the hard direction; 128 and 64 sets are configured-down points, reached through the override below. The skeleton's DCU stub reads it as its default, and the environment's CCV_DCU_SETS still overrides it for a sweep. A way, sets times line bytes, fits in a page (AR 362 (1), MA rev 65): the set index, and the bank within it, are page offset, the same in the VA and the PA, so MIU sends them as ccv_miu_dcu_req's lead a cycle ahead of the PA with no synonym. It holds with no headroom at 512 sets: an L1 past 512 KiB adds ways, not sets.  Requires: CCV_DCU_SETS * CCV_P_LINE_BYTES <= 2 ** CCV_L_PAGE_SHIFT.
  // PROVISIONAL -- decided by: DA, 2026-11-15 (MA 61): the L1 is built for 512 KiB
  localparam int CCV_DCU_SETS = 512;

  // DCU's age bound on hole-filling, in cycles: a lookup that lost its bank waits at most this long; once a waiter reaches it, its bank takes no new lookup or fill until that waiter is served.
  // PROVISIONAL -- decided by: MA rev 68 (MA-16, AR 364): a start; MA's Phase 1 model sets it against AR's 729-cycle starvation case
  localparam int CCV_DCU_BANK_AGE = 16;

  // DCU's age bound on a fill's bank write, in cycles: once a ready fill write, or its dirty victim's read, has waited this long, it takes its bank's next free access cycle ahead of new lookups and queued store reads (the losing lookup queues as a bank-conflict loser), though never ahead of a booked store write or an older queued store to the same (set, way). The write then lands within this + 5 cycles of ready, so ccv_mlc_dcu_rsp's credit returns well inside its 32-cycle check (DI-37). Less than CCV_DCU_BANK_AGE.  Requires: (CCV_DCU_FILL_AGE >= 1) * (CCV_DCU_FILL_AGE < CCV_DCU_BANK_AGE) == 1.
  // PROVISIONAL -- decided by: MA re:DI-37 (MA tab rev 171): option (a), K = 4; DCU tab rev 114, part 1's fill write paragraph
  localparam int CCV_DCU_FILL_AGE = 4;

  // Cycles a landing fill holds every go on DCU's response slots, h: its answer count is taken from fcnt at the lead and counted from F + 1, so the one held cycle is F itself (DI-169 option (a); the model holds every go at a fill's F, as the RTL). A term of CCV_DCU_RSP_STAGE_BOUND's drain, whose require refuses h = 2 (four landings a turnaround would hold 8 of its 9 cycles). 0 would need the count a cycle ahead of the payload (a lead req_id on ccv_mlc_dcu_rsp, or a DCU-side count keyed before the landing), not asked now.  Requires: (CCV_DCU_FILL_HOLD >= 0) * (CCV_DCU_FILL_HOLD <= 1) == 1.
  // PROVISIONAL -- decided by: MA rev 476 (DI-169 option (a))
  localparam int CCV_DCU_FILL_HOLD = 1;

  // A store hit's bank read to its bank write, in cycles: the read goes only when its write can be booked this many cycles on, and the merged line goes back to the bank exactly then (TI-483). DCU's model's Config::gap (its environment knob CCV_DCU_STORE_GAP). Twice a term of CCV_DCU_RSP_STAGE_BOUND's derive (MA rev 468, DI-161 (a), DI-162).  Requires: CCV_DCU_GAP >= 1.
  // PROVISIONAL -- decided by: MA rev 501 (MA-69): one more cycle so the merge's corrected read has its syndrome stage; the bounds follow by their derives
  localparam int CCV_DCU_GAP = 6;

  // Requests a DCU miss buffer's merge list holds, so the stores a fill merges ahead of its write (MA-12; the model's Config::merge, dcu_mshr's LD); it bounds the fill's ready (F + k + 3) and so ccv_mlc_dcu_rsp's credit (DI-107, DI-108). The require is that channel's bound from MIU's send to the credit back, in cycles (DI-108): send to landing 3; ready at VICTIM_AT 1, 3; the merged stores (this + 2); CCV_DCU_FILL_AGE; one booked store write, 6 (gap 5 + 1); the bank's other held fills' read and write, 2 (CCV_CREDIT_DEPTH - 1); read to write 2; the write 1; the credit back 1. 32 today, exactly CCV_P_TIMEOUT_N. DI's model checks a fill merges at most the list (peak bin dcu_fill_merge_max, control dcu-fill-merge-uncapped), and dcu_mshr asserts its list count within LD.  Requires: 3 + 3 + (CCV_DCU_FILL_MERGE_MAX + 2) + CCV_DCU_FILL_AGE + 6 + 2 * (CCV_CREDIT_DEPTH - 1) + 2 + 1 + 1 <= CCV_P_TIMEOUT_N.
  // PROVISIONAL -- decided by: MA rev 401 (re:DI-107), MA rev 402 agreeing DI-108
  localparam int CCV_DCU_FILL_MERGE_MAX = 4;

  // The slot-guarantee level's age for a late answer DCU owes on the response slots (MA-67; the parked ones and any bank answer): DCU raises the level while any such answer has waited this many cycles from its bank read, not from its missed slot (MA rev 416 (2)), and drops it the cycle after none has (MA rev 419 (1)). 8 over 16: both cost 0 on S1 and stream w16/w32 (MI-135), and 8 bounds tighter. A fill answer ages against CCV_DCU_PARK_W_FILL instead. A term of CCV_DCU_RSP_STAGE_BOUND.  Requires: CCV_DCU_PARK_W >= 1.
  // PROVISIONAL -- decided by: MA rev 410 (final), AR 499
  localparam int CCV_DCU_PARK_W = 8;

  // The slot-guarantee level's age for a fill answer, counted from the cycle it is ready to launch (MA rev 420, 422): a fill answer holds its fill buffer and so its ccv_mlc_dcu_rsp credit until it launches, and at CCV_DCU_PARK_W its slot wait would put the launch at F + 32, the credit check's own bound (AR 501). At 4 the launch is CCV_DCU_FILL_ANSWER_BOUND after F, with the margin that require states. 0 would raise the level on every fill answer that misses a slot, a yield with no bound to buy (MA rev 422); +0.51% on coremark128 against 8 (DI-125).  Requires: (CCV_DCU_PARK_W_FILL >= 1) * (CCV_DCU_PARK_W_FILL <= CCV_DCU_PARK_W) == 1.
  // PROVISIONAL -- decided by: MA rev 422
  localparam int CCV_DCU_PARK_W_FILL = 4;

  // k, DCU's park cap per bank (MA-67 (3), MA rev 413-414): a bank issues no read while k of its late answers are parked, so the excess waits in its bank queue holding its entry credit and no data. DCU-internal (AR 499 (3)); a term of CCV_DCU_PARK and of the bank-queue bound.  Requires: CCV_DCU_PARK_BANK >= 1.
  // PROVISIONAL -- decided by: MA rev 414
  localparam int CCV_DCU_PARK_BANK = 2;

  // R, a bank read's cycles from issue to the last cycle it can take a park entry: a CE entry is written at D + 7 (DI-153, MA rev 460). The CE is classified inside dcu_bdat during D5; dcu_bdat flops the OR of the 8 words' correctable bits at D5's edge (its output at D6), and dcu_park, which cannot write under an input (CG-5), flops it and writes from its second staged descriptor copy at D7. A lost answer's entry is written at D5 from the first copy. (5 before, DI-143, MA rev 452, which ignored that both must be flops; 3 before that.) DCU-internal, no MIU-visible latency; a term of CCV_DCU_PARK_INFLIGHT.  Requires: CCV_DCU_READ_TO_SLOT >= 1.
  // PROVISIONAL -- decided by: DI-128; DI-143; DI-153
  localparam int CCV_DCU_READ_TO_SLOT = 7;

  // i, a bank's reads already issued within a read's lateness when its k-th answer parks, so they can still park past the cap (DI-125): cdiv(R + 1, 2) with R = CCV_DCU_READ_TO_SLOT and 2 the bank's read interval (one read every other cycle, the 2-cycle bank turn CCV_DCU_LOAD_QUEUE_BOUND already counts; DI-128). Measured on coremark128: a bank's peak is k + 1 (DI-126). The require is a set's parked answers against its ways, each parked answer pinning its line (MA rev 423).  Derived: = cdiv(CCV_DCU_READ_TO_SLOT + 1, 2).  Requires: CCV_DCU_PARK_BANK + CCV_DCU_PARK_INFLIGHT < CCV_DCU_WAYS.
  // PROVISIONAL -- decided by: DI-128 (MA rev 428)
  localparam int CCV_DCU_PARK_INFLIGHT = 4;

  // Entries of DCU's response park, late answers held as descriptors pinned by check (MA-67 (3)): every bank's cap plus its reads in flight, so the park never fills by construction and the fill bound keeps no late-hold term (the DI-37 exemption goes; AR 499 (3)). No reservation at read issue (MA rev 423: it cost 0.86% to save 16 entries). DI's model CHECKs 'the response park is full', with the control park-full-banks-x-k, a park of BANKS x k, which fails (DI-126). The earlier 16 (slots x credits) is withdrawn (AR 499 (8)). 48 since a CE's entry, written at D7, counts reads issued up to D + 7 (k + i = 6 a bank; DI-153, MA rev 460; 40 at D5 under DI-143, 32 before).  Derived: = CCV_DCU_BANKS * (CCV_DCU_PARK_BANK + CCV_DCU_PARK_INFLIGHT).
  // PROVISIONAL -- decided by: MA rev 423
  localparam int CCV_DCU_PARK = 48;

  // L_c, MIU's issue-to-slot horizon: from the cycle the slot-guarantee level gates a lookup's slot choice (tag 03, the ownership flopped at H-1) to the contracted answer's valid on that response slot (H+6), 8 cycles (MI-135 (1)). Once the level stands MIU contracts nothing new, so every response slot is free for DCU's late answers within this. A term of CCV_DCU_RSP_STAGE_BOUND and CCV_DCU_FILL_ANSWER_BOUND.
  // PROVISIONAL -- decided by: MI-135, from miu_pair's RTL
  localparam int CCV_MIU_SLOT_HORIZON = 8;

  // L_f, DCU's fill-answer slot horizon: a noticed refill is promised at its notice and launches 1 + CCV_LAT_FILL_NOTICE later, the one fill answer that is a contract able to block a re-read (DI-122 (1)). The bounds take max(CCV_MIU_SLOT_HORIZON, this).  Derived: = 1 + CCV_LAT_FILL_NOTICE.
  // PROVISIONAL -- decided by: DI-122
  localparam int CCV_DCU_FILL_SLOT_HORIZON = 5;

  // A parked answer's response stage, from its bank read to its launch, in cycles with a ccv_dcu_miu_rsp credit available (a consumer's credit is shared back-pressure, MA rev 414 (1)): W, the level's path, the slots' horizon, 1, and the drain of every answer that can rank ahead of it on the four slots, priced at the worst alignment over a fill buffer's least turnaround, turn = CCV_LAT_FILL_NOTICE + 1 + CCV_RT_ABUT + CCV_CREDIT_TURNAROUND (9; MA rev 476, DI-169 option (a) with (c)): ahead of it the fill answers (CCV_CREDIT_DEPTH fill buffers x CCV_DCU_FILL_MERGE_MAX, which rank first, MA rev 421 (a)), the park, and the cycles each fill holds every go (CCV_DCU_FILL_HOLD at F, LOOKUPS x CD x h); per turnaround the park gets at least LOOKUPS x (turn - CD x h) - CD x MM slots (4), so the term is cdiv((16 + 48 + 16) x 9, 4) = 180, and the require (that rate positive) is what refuses h = 2; then (gap + 2): a re-read the fill-first rule holds while the free slots do not outnumber the fill answers owed (MA rev 467 (1)), at most one gap; and (FILL_AGE + gap + 1): one held fill's answer ahead of it (MA rev 467, DI-159); gap is CCV_DCU_GAP. Not counted from the level's rise: MIU's 2-cycle reaction (MI-163) is CCV_LAT_SLOT_GUAR, already a term (DI-162, MA rev 469). 218 with those terms (216 at CCV_DCU_GAP 5; MA-69), a worst case, not a target (29 measured on coremark128; 52 when the drain was cdiv(CD x MM + PARK, LOOKUPS), which assumed the fills' answers spread over the open cycles; the way back is h = 0, the count known at F, not asked now); 35 since CCV_DCU_READ_TO_SLOT went to 7 (DI-153, MA rev 460; 33 at 5 under DI-143, 31 before). The slot-starvation guarantee of AR 497; DI's model CHECKs it with the control dcu-no-yield, and MIU's side is the level's receive assertion (control miu-ignores-level). A term of CCV_DCU_LOAD_QUEUE_BOUND and the probe read's require (CCV_LAT_MLC_WBACK).  Derived: = CCV_DCU_PARK_W + CCV_LAT_SLOT_GUAR + max(CCV_MIU_SLOT_HORIZON, CCV_DCU_FILL_SLOT_HORIZON) + 1 + cdiv((CCV_CREDIT_DEPTH * CCV_DCU_FILL_MERGE_MAX + CCV_DCU_PARK + CCV_DCACHE_LOOKUPS * CCV_CREDIT_DEPTH * CCV_DCU_FILL_HOLD) * (CCV_LAT_FILL_NOTICE + 1 + CCV_RT_ABUT + CCV_CREDIT_TURNAROUND), CCV_DCACHE_LOOKUPS * ((CCV_LAT_FILL_NOTICE + 1 + CCV_RT_ABUT + CCV_CREDIT_TURNAROUND) - CCV_CREDIT_DEPTH * CCV_DCU_FILL_HOLD) - CCV_CREDIT_DEPTH * CCV_DCU_FILL_MERGE_MAX) + (CCV_DCU_GAP + 2) + (CCV_DCU_FILL_AGE + CCV_DCU_GAP + 1).  Requires: CCV_DCACHE_LOOKUPS * (CCV_LAT_FILL_NOTICE + 1 + CCV_RT_ABUT + CCV_CREDIT_TURNAROUND - CCV_CREDIT_DEPTH * CCV_DCU_FILL_HOLD) - CCV_CREDIT_DEPTH * CCV_DCU_FILL_MERGE_MAX > 0.
  // PROVISIONAL -- decided by: MA rev 423; the two store terms MA rev 468 (DI-161 (a), DI-162); the drain at the turnaround's rate MA rev 476 (DI-169)
  localparam int CCV_DCU_RSP_STAGE_BOUND = 218;

  // A fill answer's launch after its fill F, in cycles with a response credit available: launch-ready at F + (CCV_LAT_FILL_NOTICE - 1) + (CCV_DCU_FILL_MERGE_MAX + 1) behind the merged stores (DI-124), then its slot wait at CCV_DCU_PARK_W_FILL: the level's path, the slots' horizon, 1, and the other fill answers' drain on four slots (they rank ahead of parked re-reads, MA rev 421). The require holds its fill buffer's ccv_mlc_dcu_rsp credit, flopped return pulse included (+ 1), within that channel's CCV_P_TIMEOUT_N (AR 501): no literal 20 or 28.  Derived: = (CCV_LAT_FILL_NOTICE - 1) + (CCV_DCU_FILL_MERGE_MAX + 1) + CCV_DCU_PARK_W_FILL + CCV_LAT_SLOT_GUAR + max(CCV_MIU_SLOT_HORIZON, CCV_DCU_FILL_SLOT_HORIZON) + 1 + cdiv(CCV_CREDIT_DEPTH * CCV_DCU_FILL_MERGE_MAX, CCV_DCACHE_LOOKUPS).  Requires: CCV_DCU_FILL_ANSWER_BOUND + 1 < CCV_P_TIMEOUT_N.
  // PROVISIONAL -- decided by: MA rev 422
  localparam int CCV_DCU_FILL_ANSWER_BOUND = 27;

  // A bank waiter's wait from D to its read, derived from structure as MA-60's store-read bound (MA rev 417): CCV_DCU_BANK_AGE, then each 2-cycle bank turn of what can go ahead: the other lookups (QDEPTH - 1) thrice over (each may be a CE answered twice, its re-read queued in the bank, MA rev 443 (2)), booked writes 2, a fix 1, held fills 2 x MSHR_PER_BANK, and the park's re-reads k + i (MA rev 423); plus one capped episode, a response stage. A latency bound of DCU's, not a new mechanism. 406 at CCV_DCU_GAP 6 (MA-69: lifetime 2 x (406 + 218) + 2 = 1250, the probe read 406 + 218 + 55 = 679); 404 since the response stage's drain is priced at the fill turnaround's rate (MA rev 476, DI-169); 240 when the response stage took MA rev 468's two store terms (DI-161 (a), DI-162): its lifetime 2 x (404 + 216) + 2 = 1242 and the probe read 404 + 216 + 55 = 675, both under 2048 (MA rev 476; 586 and 347 at 240 and 52); 223 since a CE is answered twice and a CE's park entry counts (CCV_DCU_CE_SECOND on, TI-729; CCV_DCU_READ_TO_SLOT 7, DI-153, MA rev 460; 185 before, then 215, then 219 at R = 5); its lifetime 2 x (219 + 33) + 2 = 506 and the probe read 219 + 33 + 55 = 307, both under 2048; measured max 78 over 71 kernels without the re-reads. The require holds a CE'd load's whole lifetime within the memory timeout: its first answer and its re-read, each a bank wait and a response stage, plus 2 (MA rev 443, TI-729); the probe read's adds MLC's writeback ack (CCV_LAT_MLC_WBACK).  Derived: = CCV_DCU_BANK_AGE + 2 * (3 * (CCV_DCU_BANK_QDEPTH - 1) + 2 + 1 + 2 * CCV_DCU_MSHR_PER_BANK + CCV_DCU_PARK_BANK + CCV_DCU_PARK_INFLIGHT) + CCV_DCU_RSP_STAGE_BOUND.  Requires: 2 * (CCV_DCU_LOAD_QUEUE_BOUND + CCV_DCU_RSP_STAGE_BOUND) + 2 < CCV_P_TIMEOUT_MEM.
  // PROVISIONAL -- decided by: MA rev 443 (2)
  localparam int CCV_DCU_LOAD_QUEUE_BOUND = 406;

  // The longest a store hit's merge read waits in its bank queue, from placement to read; 0 for an undeferred hit. CCV_DCU_BANK_AGE, then each 2-cycle bank turn of what can go ahead of it: the other lookups (QDEPTH - 1) thrice over (a lookup's read, its mispredict re-read and its CE re-read), booked writes 2, a re-read 1, held fills 2 x MSHR_PER_BANK, and the park's re-reads k + i; then one old-park episode, CCV_DCU_RSP_STAGE_BOUND - CCV_DCU_PARK_W (MA rev 468, DI-161 (b)): 398 at CCV_DCU_GAP 6 (MA-69); 396 (MA rev 476, DI-169; 232 at a response stage of 52). CCV_DCU_LOAD_QUEUE_BOUND's bank-turn terms in full, without the response stage. 188 at CCV_DCU_READ_TO_SLOT 7 (DI-153, MA rev 460; 186 at 5; 146 under MA-60's form with 2 x (QDEPTH - 1) and no park terms); it replaces MA-60's CCV_DCU_ST_WAIT_MAX, which was never a param. A bound, not a performance figure: the DCU model's CHECK asserts no store hit waits longer, its control CCV_DCU_ST_CONFLICT set past the bound. CCV_CRU_DONE_HOLD derives from it once it lands (MA rev 356 (b)).  Derived: = CCV_DCU_BANK_AGE + 2 * (3 * (CCV_DCU_BANK_QDEPTH - 1) + 2 + 1 + 2 * CCV_DCU_MSHR_PER_BANK + CCV_DCU_PARK_BANK + CCV_DCU_PARK_INFLIGHT) + (CCV_DCU_RSP_STAGE_BOUND - CCV_DCU_PARK_W).  Requires: CCV_DCU_STORE_READ_BOUND >= CCV_DCU_BANK_AGE.
  // PROVISIONAL -- decided by: MA rev 454 (DI-145 (2))
  localparam int CCV_DCU_STORE_READ_BOUND = 398;

  // MLC's writeback ack: from the valid of DCU's writeback on ccv_dcu_mlc_req to its ack's arrival on ccv_mlc_dcu_rsp (AR 499 (5)): a hop in, MLC's request-port queue (2^CCV_P_W_REQ_FET_MLC FET ifills and one host request at its round-robin pick), the pipe, a ccv_mlc_dcu_rsp credit (every fill returns one within CCV_P_TIMEOUT_N), the credit's hop back and the ack's hop. It rests on MLC's four rules (AR 499 (5) (i)-(iv)): inclusive of every DCU line, request state for every DCU req_id (so ccv_dcu_mlc_req is never held, CCV_P_TIMEOUT_N), a writeback acked without waiting on any probe, and acks ahead of fills at the response pick. The require is the probe read, a pinned line's read behind the bank queue and a response stage and then this ack, within ccv_mlc_dcu_probe's CCV_P_TIMEOUT_MEM (AR 499 (6)); DI CHECKs it once a kernel probes, binned (dcu_prb_read_wait_max) until then.  Derived: = 3 * CCV_LAT_HOP + 2 ** CCV_P_W_REQ_FET_MLC + 1 + CCV_LAT_MLC_PIPE + CCV_P_TIMEOUT_N.  Requires: CCV_DCU_LOAD_QUEUE_BOUND + CCV_DCU_RSP_STAGE_BOUND + CCV_LAT_MLC_WBACK < CCV_P_TIMEOUT_MEM.
  // PROVISIONAL -- decided by: AR 499 (as MLC's owner until an MLC agent exists), provisional with CCV_LAT_MLC_PIPE
  localparam int CCV_LAT_MLC_WBACK = 55;

  // Lookup entries in each DCU bank's queue, and MIU's entry credits for that bank (MA-25): a hard reservation, so DCU never refuses a request and never holds more. MIU's counters reset full, a request to the bank spends one at send, and DCU returns one on ccv_dcu_miu_cred's ent_ret as an entry leaves the queue (answered, or gone to MLC as a miss; a fill uses its fill buffer, not an entry). The skeleton's stubs read it as their default, and the environment's CCV_DCU_BANK_QDEPTH overrides it in both for a test of the hold.  Requires: CCV_DCU_BANK_QDEPTH >= 1.
  // PROVISIONAL -- decided by: MA-25 (MA-24 under AR 382; Phase 1 cm128 at gap 5, 5,130,918 cycles with credits)
  localparam int CCV_DCU_BANK_QDEPTH = 16;

  // Return records in each quarter of miu_rec, each quarter holding a preselected free record, as miu_ids does (MI-99): the require holds CCV_MIU_MEMOPS_INFLIGHT to a multiple of 4, so the quarters are equal.  Derived: = CCV_MIU_MEMOPS_INFLIGHT // 4.  Requires: CCV_MIU_REC_QUARTER * 4 == CCV_MIU_MEMOPS_INFLIGHT.
  // PROVISIONAL -- decided by: MIU model session, with CCV_MIU_MEMOPS_INFLIGHT
  localparam int CCV_MIU_REC_QUARTER = 2;

  // Store-data entries in each DCU bank, and MIU's store-data credits for that bank (MA-25): a store spends one beside its entry credit, and DCU returns it on ccv_dcu_miu_cred's std_ret once the store's write leaves (after its merge, which a miss waits for). No more than CCV_DCU_BANK_QDEPTH. The skeleton's stubs read it as their default, and the environment's CCV_DCU_BANK_STDATA overrides it in both.  Requires: (CCV_DCU_BANK_STDATA >= 1) * (CCV_DCU_BANK_STDATA <= CCV_DCU_BANK_QDEPTH) == 1.
  // PROVISIONAL -- decided by: MA-25 (MA-24 under AR 382): the store-data peak MA's Phase 1 cm128 held at 12 a bank
  localparam int CCV_DCU_BANK_STDATA = 12;

  // ccv_miu_dcu_req's lead set_index: a lookup's set, physical address bits [log2 CCV_P_LINE_BYTES + this - 1 : log2 CCV_P_LINE_BYTES], [15:7] at 512 sets. A sweep's smaller CCV_DCU_SETS override uses its low bits. Its low clog2(CCV_DCU_BANKS) bits are the lookup's bank (AR 364).  Derived: = clog2(CCV_DCU_SETS).
  // PROVISIONAL -- decided by: AR 362 (4), MA rev 65: follows CCV_DCU_SETS
  localparam int CCV_W_DCU_SET = 9;

  // L1 data cache ways, least recently used replaced (MA-15, AR rev 344). The skeleton's DCU stub reads it as its default, and the environment's CCV_DCU_WAYS still overrides it (1 to 16) for a sweep or a kernel that needs evictions.
  // PROVISIONAL -- decided by: AR's L1 capacity sweep (MA-3 (a)); 8 ways since TI rev 234's sweep (AR rev 320)
  localparam int CCV_DCU_WAYS = 8;

  // Entries in DCU's UE location table (AR 370 (3); DA rev 124: a clean line's uncorrectable error is recovered only a bounded number of times). Each holds a location: the array row a line occupied (bank, instance and row, MA-19's 13 bits), not the line's address, since a bad bit is physical. A clean line's first UE at a location is recovered (invalidated, refetched as a miss) and recorded; a second at a recorded location, or one that finds the table full, is a hard error, core-fatal on ccv_dcu_cru_err. Cleared only by reset; host-readable, so repair can map the rows out. MA's to size. The skeleton's DCU stub reads it as its default, and the environment's CCV_DCU_UE_TRACK overrides it for a test of the full table.  Requires: CCV_DCU_UE_TRACK >= 1.
  // PROVISIONAL -- decided by: MA-19 (re AR 370 (3), DA rev 124): one entry per spare row, 16 data instances
  localparam int CCV_DCU_UE_TRACK = 16;

  // DCU's way predictor: the width of each way's partial-tag fold, the XOR fold of the line's tag, PA[47:7+log2 CCV_DCU_SETS]: the page's part PA[47:16] in its k-bit chunks XOR the page offset's tag bits PA[15:7+log2 sets] in theirs, the latter empty at the built 512 sets (MA-35, MA-33 (3); sim/skel/wayfold.h and rtl/common/ccv_common_wayfold.sv, the one fold MIU's TLB and DCU's table write share; AR 405 (3)). 0 turns prediction off (the hit is then 9, CCV_LAT_L1_HIT_BASE), 1 to 16 on (the hit is 8). When on, the fold table is flops in dcu_bctl, not a register file: 64 sets x 8 ways x this a bank, 12,288 flops at 3, written only on a fill or eviction (MA-30). MIU sends the lookup's fold as ccv_miu_dcu_req's pa_fold, since DCU cannot fold the PA itself in H+3 within 25 NGD. The p1 model's CCV_P1_WAYPRED maps to it. MA's to move, AR's runs deciding.  Requires: CCV_DCU_WAYPRED_BITS <= 16.
  // PROVISIONAL -- decided by: DA rev 128 (MA-23), MA-26; MA-30, AR 405; AR 439 (MA rev 261): 3, a wash with 4 (cm32priv -0.36%, cm128priv +0.29% inside +-0.43% seed spread, S1 -0.01%) for 4,096 fewer flops; 2 out (+2.79% cm128priv)
  localparam int CCV_DCU_WAYPRED_BITS = 3;

  // How the way predictor chooses among the ways whose fold matches: 0 index (the lowest matching way), 1 recent (the most recently used). 0 since MA-30 and AR 405: the tag RF keeps no LRU and PLRU moved to dcu_bctl's flops, so recent is dropped and stays only for the models' sweeps. Read only when CCV_DCU_WAYPRED_BITS is not 0. The p1 model's WPSEL maps to it (MA-26, AR 386).  Requires: CCV_DCU_WAYPRED_SEL <= 1.
  // PROVISIONAL -- decided by: DA rev 128 (MA-23), MA-26; MA-30, AR 405: index (recent dropped)
  localparam int CCV_DCU_WAYPRED_SEL = 0;

  // ccv_miu_dcu_req's pa_fold width (MA-30, AR 405): CCV_DCU_WAYPRED_BITS, kept at 1 bit, unread, when prediction is off.  Derived: = max(1, CCV_DCU_WAYPRED_BITS).
  // PROVISIONAL -- decided by: with CCV_DCU_WAYPRED_BITS
  localparam int CCV_W_PA_FOLD = 3;

  // The period of RAU's fallback demotion, in cycles (OA 585 (1), WA-16 (3), WA-17 (3), AR 471, AR 477): RAU demotes a resident warp when a ready warp has waited this long for a tier-1 slot, for forward progress (a CTA wider than tier 1 whose warps neither miss the MLC nor wait at a barrier). OOE's head-stall fallback report is gone, and with it the double report per miss (50 firing before the MLC trigger at 75). CRU sends it to RAU as ccv_cru_rau_cfg's demotion_threshold (CCV_W_DEMOTION_THRESHOLD). It stays 50 until OI's run with the fallback at 50 and at 2,048; WA then sets it. Earlier: OOE's CSR-programmable backstop to the MLC trigger.
  // PROVISIONAL -- decided by: Stage 4b sweep
  localparam int CCV_DEMOTION_THRESHOLD = 50;

  // Threshold of the MLC-miss demotion trigger, the primary one: how long an MLC miss may hold the ROB head before the warp demotes. A CSR, one per trigger (Q18). 75 (OA 519, which voids AR rev 123's 50): on 0dcdeab6+669cfdde with DCU p1, seeds 1-3, the model MIU gives S1 -1.82%, gtr4 -3.04%, gtw32 -2.33% and vadd6 +0.73% against 50. The stub's gtw32 +1.3% is accepted while the stub is the default, and the ruling reopens if the model MIU fails M0. Formal sets all three small. Replaces the OOE model's demote_mlc_miss knob.  Requires: CCV_DEMOTION_THRESHOLD_MLC > CCV_LAT_MLC_HIT_MAX.
  // PROVISIONAL -- decided by: RAU per-block session (register OA-8)
  localparam int CCV_DEMOTION_THRESHOLD_MLC = 75;

  // MLC's tag and data pipeline for a hit, from a request accepted at its port to the response leaving it. A placeholder until MLC's session; it bounds CCV_LAT_MLC_HIT_MAX, so a deeper MLC breaks the demotion threshold's require rather than the trigger.
  // PROVISIONAL -- decided by: MLC per-block session
  localparam int CCV_LAT_MLC_PIPE = 12;

  // MLC's worst hit, counted from the L1 miss to OOE holding the completion: DCU to MLC and back, MLC's pipe, the queue at MLC's rate-1 request port behind FET's ifills, the other requester at MLC's pick (the uncontended hit: DCU's unsent misses ahead of it, up to CCV_DCU_MSHR - 1 in a burst, are load, which the trigger treats as a miss (AR 475)), the refill's notice and MIU's pass-through, and the completion's hop. A load that missed L1 and still blocks its warp's ROB head past CCV_DEMOTION_THRESHOLD_MLC, which must exceed this, has missed MLC or is queued as long; either is worth a swap, and nothing shorter is demoted by that trigger (CCV_TIER1_WARPS: true misses only).  Derived: = 2 * CCV_LAT_HOP + CCV_LAT_MLC_PIPE + 2 ** CCV_P_W_REQ_FET_MLC + CCV_LAT_FILL_NOTICE + CCV_LAT_MIU_FILL + CCV_LAT_HOP.
  // PROVISIONAL -- decided by: with CCV_LAT_MLC_PIPE
  localparam int CCV_LAT_MLC_HIT_MAX = 28;

  // FET's fairness rule, refined (AR's rev 121): the warp's picks are min-PC, except that the group holding lane r, the rotating pointer, issues at the N-th pick since a pick last included lane r, that is after N-1 picks without it, as ccv-sim counts (FA's FI-15, FET F15 (19), rev 124). The counter restarts whenever a pick includes lane r, by either path, and r then advances to the next live lane not waiting. Every eligible lane's group issues within CCV_WARP_LANES x N of the warp's picks, the forward-progress guarantee (IS-17, O-60). 48 is the smallest N whose cost on every kernel of CP's corpus is within 1% of the rule off (rope +0.46%), with the spin-wait handing over in 314 issue groups; TI's timed sweep at 32, 48 and 64 confirms it. ccv-sim's -fairness takes it (tools/gen-oracle.sh).
  // PROVISIONAL -- decided by: AR's rev 121; TI's timed sweep (IS-17)
  localparam int CCV_FAIR_N = 48;

  // FET's pick counter for the fairness rule, which migrates with the warp's PCs so a swap does not reset it. It holds 0 to CCV_FAIR_N, both ends: a demotion sets it to N (FI-34 (1)), so a power-of-two N needs the extra bit.  Derived: = clog2(CCV_FAIR_N + 1).
  // PROVISIONAL -- decided by: with CCV_FAIR_N
  localparam int CCV_W_FAIR_CNT = 6;

  // Threshold of the barrier-wait demotion trigger: how long a barrier wait may hold the ROB head before the warp demotes. A CSR (Q18). Starts at the fallback's value. Replaces the OOE model's demote_barrier knob.
  // PROVISIONAL -- decided by: RAU per-block session (register OA-8)
  localparam int CCV_DEMOTION_THRESHOLD_BARRIER = 50;

  // Threshold of the WAIT demotion trigger (PF-63/64): how long a warp may sit in a timed or monitored wait (ccv_ooe_rau_status waiting, with stalled) before RAU demotes it, a kind of its own, distinct from the barrier's, so an uncontended sleeper is not demoted at a barrier's pace (WA 171). 128 is OA's structural starting value; OA re-prices it from OI's run once a kernel with waits runs.
  // PROVISIONAL -- decided by: OI's model run over the compiler snapshot's wait kernels (OA 666)
  localparam int CCV_DEMOTION_THRESHOLD_WAIT = 128;

  // How many cycles before a parked warp's timed-wait deadline RAU starts its restore (PF-63), so the warp is resident near its deadline rather than a restore later: CRU raises cru_twake to RAU this many cycles early for a parked waiter (to SYU at the deadline itself). WA's starting value; an early restore is a legal spurious wake.
  // PROVISIONAL -- decided by: RAU per-block session (WA), from a run with timed waits
  localparam int CCV_RAU_WAKE_LEAD = 40;

  // A warp's divergence state as it migrates between FET and PCA, packed from bit 0: lane_pcs (lane 0 at the LSBs), pc_upper, fair_ptr, fair_cnt, live_mask. Derived, so the PC narrowing (TI-840: CCV_W_LANE_PC 23, CCV_W_PC_UPPER 24) and any new per-warp bit move it, and CCV_FET_MIG_BEATS with it. Provisional as CCV_W_FAIR_CNT is.  Derived: = CCV_WARP_LANES * CCV_W_LANE_PC + CCV_W_PC_UPPER + CCV_W_FAIR_PTR + CCV_W_FAIR_CNT + CCV_W_LANE_MASK.
  // PROVISIONAL -- decided by: with CCV_FAIR_N
  localparam int CCV_W_FET_MIG_STATE = 1051;

  // Beats of one migration of FET's divergence state, each way: the state zero-padded to CCV_FET_MIG_BEATS x CCV_W_MIG_BEAT, beat b carrying bits 212b+211:212b, sent in order 0 up, one credit each (WA rev 199). Five today (1,051 bits); four once TI-840's narrowing lands. The beats fit inside the GPR transfer's CCV_MIGRATION_CYCLES, which is required, so the divergence state never lengthens a swap.  Derived: = cdiv(CCV_W_FET_MIG_STATE, CCV_W_MIG_BEAT).  Requires: (CCV_FET_MIG_BEATS <= 2 ** CCV_W_FET_MIG_BEAT_IDX) * (CCV_FET_MIG_BEATS <= CCV_MIGRATION_CYCLES) == 1.
  // PROVISIONAL -- decided by: with CCV_FAIR_N
  localparam int CCV_FET_MIG_BEATS = 5;

  // Credits a slot of ccv_ooe_miu_memop holds (schema credits_param), in place of CCV_CREDIT_DEPTH: MIU's 40-entry shared memop queue over the channel's 4 slots: each credit is one entry of the shared queue, returned on the memop's arrival slot when it frees and OOE throttles its memop issue instead of MIU refusing an address (MA-5). MIU returns an entry-holding memop's credit on its arrival slot when the entry frees, a bulk discard's as it takes it. At least the credit loop, so the slot still runs at full rate; a repeated link adds its 2(N + bnd_rx) to it, as to CCV_CREDIT_DEPTH.  Requires: CCV_MEMOP_CREDITS >= CCV_CREDIT_DEPTH.
  // PROVISIONAL -- decided by: MA (MIU memop queue sizing), ruled by AR
  localparam int CCV_MEMOP_CREDITS = 10;

  // Cycles OOE holds a walked uop's decode-queue credit past its rewind beat's send cycle, so the credit on ccv_ooe_fet_decq_credit lands at FET no earlier than the beat on ccv_ooe_fet_redirect (AR 395 (2)): the redirect crossing less the credit crossing, from params/links.json, when that is positive. FET migrates a demoted warp once its credits are back to full, so a credit that overtook its beat would let FET decide the lanes in no beat before the beat landed. 0 while the two crossings are equal. OOE's model and RTL read it.  Derived: = max(0, link_n('ooe_fet_redirect') + bnd_rx('ooe_fet_redirect') - link_n('ooe_fet_decq_credit') - bnd_rx('ooe_fet_decq_credit')).  Requires: link_n('ooe_fet_decq_credit') + bnd_rx('ooe_fet_decq_credit') + CCV_LAT_DECQ_CREDIT_DELAY >= link_n('ooe_fet_redirect') + bnd_rx('ooe_fet_redirect').
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_DECQ_CREDIT_DELAY = 0;

  // Width of the block clock gate's hysteresis thresholds, which are CSR fields (Q-47): up to 63 cycles. The thresholds are ccv_common_clk inputs; CCV_CG_HYST_QUIESCE and CCV_CG_HYST_STALL are their reset values.
  // PROVISIONAL -- decided by: the CSR map (Q-47)
  localparam int CCV_CG_HYST_W = 6;

  // Block clock gate (ccv_common_clk): consecutive quiesced cycles before the gate closes -- the reset value of the block's hysteresis CSR (Q-47). Placeholder. Too short and a block thrashes between sleep and wake on bursty traffic, paying the wake hold each time; too long and it burns clock power idling. A block programs its own through the CSR. Over 3 (WA-41, WI-114 (6)): RAU's rau_kill drops a reset term that is redundant only while the gate stays open through the 3 cycles after rst_n rises, which the reset value alone governs, since no CSR write lands that early.  Requires: CCV_CG_HYST_QUIESCE > 3.
  // PROVISIONAL -- decided by: power analysis, with the first real block
  localparam int CCV_CG_HYST_QUIESCE = 8;

  // Block clock gate: consecutive stalled cycles before the gate closes. Longer than the quiesce hysteresis by default, because a stall usually ends on its own within a few cycles and a stalled block holds work that sleeping only delays. Placeholder, as CCV_CG_HYST_QUIESCE.
  // PROVISIONAL -- decided by: power analysis, with the first real block
  localparam int CCV_CG_HYST_STALL = 16;

  // ROB entries per tier-1 warp. 36 (DA rev 139, PF-55's light point: ROB 36 over OA 578's 32 for headroom; rob_tag 8 bits); 32 for the first build before.
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_ROB_DEPTH = 36;

  // rob_tag: the tier-1 slot's ROB (2 bits) and the entry index in it (CCV_P_W_ROB_IDX). Carries no age, since the ROB is circular (A-41).  Derived: = clog2(CCV_ROB_INSTANCES) + clog2(CCV_P_ROB_DEPTH).
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_W_ROB_TAG = 8;

  // ROB entry index within one tier-1 warp's ROB: the low part of rob_tag, and the width of a bulk discard's discard_tail (an overlay on displacement[5:0], A-41; [4:0] at ROB 32).  Derived: = clog2(CCV_P_ROB_DEPTH).
  // PROVISIONAL -- decided by: OOE per-block session, with CCV_P_ROB_DEPTH
  localparam int CCV_P_W_ROB_IDX = 6;

  // An RS entry's index, as ccv_ooe_miu_memop carries it and MIU echoes it on ccv_miu_ooe_cmpl, so a completion names the entry it wakes with no lookup on its path (OA-23). Both RS classes' entries in one index space, the wakeup matrix's.  Derived: = clog2(CCV_P_RS_RCU + CCV_P_RS_MIU).
  // PROVISIONAL -- decided by: OOE per-block session, with CCV_P_RS_RCU and CCV_P_RS_MIU
  localparam int CCV_P_W_RS_IDX = 6;

  // Branch checkpoints per warp, held in FET: PC-group state saved at each unresolved branch, restored from checkpoint_id plus taken_mask on a mispredict. Fetch stalls a warp when all are in use.
  // PROVISIONAL -- decided by: FET per-block session
  localparam int CCV_P_BR_CKPTS = 4;

  // checkpoint_id, on ccv_fet_dec_instr, ccv_dec_ooe_uop and ccv_ooe_fet_redirect. Provisional rather than settled because it follows CCV_P_BR_CKPTS, and a derived width is never more settled than its inputs (tools/gen-params.py refuses it).  Derived: = clog2(CCV_P_BR_CKPTS).
  // PROVISIONAL -- decided by: FET per-block session, with CCV_P_BR_CKPTS
  localparam int CCV_P_W_CKPT_ID = 2;

  // Reservation-station entries for RCU-class ops (lanes and RCU-executed).
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_RS_RCU = 30;

  // Reservation-station entries for MIU-class ops, 32 (DA rev 139, PF-55's light point; 15 before). With CCV_P_RS_RCU it sizes the wakeup dependency matrix, 62 x 62; each entry tracks up to six producers (A-43).
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_RS_MIU = 32;

  // Decode queue depth ahead of rename. 15 with decq_free_lag 1, was 13 (DA-106, OA's rev 327): a freed entry's credit returns an edge late, and the two extra entries cover it; DEC's credit pool follows it. 13 was for rename's take popped an edge late (option (c), DA's response OA-21); 12 before that.
  // PROVISIONAL -- decided by: DA-106 (2026-11-04)
  localparam int CCV_P_DECQ = 15;

  // Reservation-station entries one warp may hold at once, across both classes, so a stalled warp cannot fill the stations. The first-build value is both classes' total, which is no cap; the sweep sets it. Replaces the OOE model's rs_warp_cap knob.  Requires: CCV_P_RS_WARP_CAP <= CCV_P_RS_RCU + CCV_P_RS_MIU.
  // PROVISIONAL -- decided by: Stage 4b sweep (register OA-7)
  localparam int CCV_P_RS_WARP_CAP = 62;

  // Decode-queue slots one warp may hold at once, now FET's per-warp credits (TI-46, (b), DA tab rev 96): FET picks a warp only while its credits cover the next instruction's slots, counted exactly by predecode, and OOE refuses no uop for a per-warp reason. An instruction needing more slots than this (chwidth.multi) borrows, only from full credits, into a signed counter (OA's rev 263). Measured with (b) built, at r = 2 and a 13-entry queue (TI's rev 241): shares 7, 8 and 10 pass check-ooo's floors and 6 does not; on S1, 7 is +0.04% and 10 +0.02% against the pre-(b) build, and mlp, the lone-warp floor kernel, +5.8% at 7 and +2.5% at 10. OA took 10 (rev 274) on the condition that TI-21's even-stall sweep, where a larger share lets a stalled warp hold more of the queue, not lose more than 0.5% against the best share; its cycles at 5, 6, 7, 8 and 10 are 854, 877, 901, 921 and 967, so 10 is 7.3% and 8 2.2% over 7, and the largest share within 0.5% of the best passing share is 7. The counters and the return field are the same width at 7, 8 and 10. With no limit (the queue's depth), a warp stalled behind a miss held all 13 entries for its whole stall (TI-21's stall_hole). test/ooe/cg-units.json's ooe_decq unit carries the same D, since its bench builds the RTL at this parameter.  Requires: CCV_P_DECQ_WARP_MAX <= CCV_P_DECQ.
  // PROVISIONAL -- decided by: OA's rev 274 (TI-46), on its even-stall condition
  localparam int CCV_P_DECQ_WARP_MAX = 7;

  // r, the held-ahead limit (TI-46, (b)): after FET fetches a converged wait it marks for OOE's hold, the warp fetches at most this many decode-queue slots past it, and never borrows, until the released bit on ccv_ooe_fet_decq_credit or a rewind beat clears it. While held, a warp's slots in the decode queue are only those past its wait, so the held warps hold at most (warps - 1) x r, and the require leaves the working warp at least one slot, which is liveness: unheld warps clear a full queue on their own renames (OA's rev 271; the share term it had was a performance term). At 4 tier-1 warps and 13 entries it allows r <= 4; 2 is set (OA's rev 274). Measured, model-only: against parking at the wait, credits alone (r = 0) are -8.4% on layernorm-128 and -4.8% on cta-reduce-128, and r = 2 adds up to 5% more on barrier-dense code.  Requires: CCV_P_DECQ > (CCV_TIER1_WARPS - 1) * CCV_P_HELD_AHEAD.
  // PROVISIONAL -- decided by: DA tab rev 96 (TI-46)
  localparam int CCV_P_HELD_AHEAD = 2;

  // credit_count on ccv_ooe_fet_decq_credit: the decode-queue slots of one warp returned in a cycle, at rename and on a squash, up to the whole queue.  Derived: = clog2(CCV_P_DECQ + 1).
  // PROVISIONAL -- decided by: DA tab rev 96 (TI-46)
  localparam int CCV_W_DECQ_CREDIT = 4;

  // GPR rename registers deliberately left unreachable by any warp's ceiling, as margin.
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_REN_SLACK = 16;

  // GPR rename registers guaranteed to each tier-1 slot above its 16 architectural ones, reserved whether the slot is occupied or not: half the fair share of the rename pool. The reservation is what lets restore admission never wait (A-49).  Derived: = (CCV_P_PHYS_REGS - CCV_TIER1_WARPS * CCV_GPRS) // (2 * CCV_TIER1_WARPS).
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_REN_FLOOR = 16;

  // Most GPR rename registers one warp may hold above its architectural ones. Derived so that one warp at its ceiling and the others at their floors fit the pool with CCV_P_REN_SLACK to spare: ceiling + (warps - 1) x floor <= pool - slack.  Derived: = CCV_P_PHYS_REGS - CCV_TIER1_WARPS * CCV_GPRS - (CCV_TIER1_WARPS - 1) * CCV_P_REN_FLOOR - CCV_P_REN_SLACK.  Requires: CCV_P_REN_CEIL >= CCV_P_REN_FLOOR.
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_REN_CEIL = 64;

  // Predicate rename registers left as margin: none. The exact fit is deliberate; the derivation is what absorbs the risk (A-40).
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_PRED_REN_SLACK = 0;

  // Predicate rename registers guaranteed to each tier-1 slot above its 4 architectural ones, on the same rule as the GPR floor (A-39).  Derived: = (CCV_P_PRED_REGS - CCV_TIER1_WARPS * CCV_PREDS) // (2 * CCV_TIER1_WARPS).
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_PRED_REN_FLOOR = 4;

  // Most predicate rename registers one warp may hold above its architectural ones; as CCV_P_REN_CEIL.  Derived: = CCV_P_PRED_REGS - CCV_TIER1_WARPS * CCV_PREDS - (CCV_TIER1_WARPS - 1) * CCV_P_PRED_REN_FLOOR - CCV_P_PRED_REN_SLACK.  Requires: CCV_P_PRED_REN_CEIL >= CCV_P_PRED_REN_FLOOR.
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_P_PRED_REN_CEIL = 20;

  // Pipeline depth of an RCU-executed op, from RCU accepting the issue to the result in the PRF. An assumption until RCU's session confirms it.
  // PROVISIONAL -- decided by: RCU per-block session
  localparam int CCV_LAT_RCU_BASE = 3;

  // Lane pipeline depth with abutted links and no boundary flops, from RCU accepting the issue to the lane result in the PRF: the blocks' own time only. A flopped receiving end on either lane channel is a crossing's bnd_rx, counted in CCV_LAT_LANE, never here (AR's revs 300 and 301 (re:RI-16)). An assumption until LANE's session confirms it as a contract.
  // PROVISIONAL -- decided by: LANE per-block session; AR's revs 300 and 301 (re:RI-16)
  localparam int CCV_LAT_LANE_BASE = 7;

  // L1 hit latency with abutted links, from MIU accepting the memop to its completion and data leaving MIU. DCU's data array is (B), tag then data (DA rev 128): 9 with no way prediction (CCV_DCU_WAYPRED_BITS 0), 8 with it, the predicted way read beside the tags. A mispredicted hit re-reads with a second bank access under the half-rate rule, on the bank-conflict loser's path: it answers no earlier than due + 2, and MIU takes it as a miss (MA-26; AR 390, OA-442; MI-9).  Derived: = 9 - (CCV_DCU_WAYPRED_BITS > 0).
  // PROVISIONAL -- decided by: DA rev 128 (MA-23: arrays (B), tag then data, way prediction a parameter); MA-26, AR 386
  localparam int CCV_LAT_L1_HIT_BASE = 8;

  // Contracted latency of an RCU-executed op. Crosses no link after acceptance: a dependant's issue crosses the same ccv_ooe_rcu_issue link, so that link cancels out of the schedule.  Derived: = CCV_LAT_RCU_BASE.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_RCU = 3;

  // Contracted lane latency: base plus, out and back, the repeater stages (params/links.json; A-48) and a flopped receiving end's cycle (bnd_rx, AR's revs 300 and 301 (re:RI-16)). 7 at the defaults: ccv_lane_rcu_res's end at RCU is zero-cycle (RA's rev 95, under DA 114; it was flopped, 8, from AR's rev 301), and that link takes no repeater stage, ever. The lane channels are lockstep, so every copy has the same stages.  Derived: = CCV_LAT_LANE_BASE + link_n('rcu_lane_ops') + bnd_rx('rcu_lane_ops') + link_n('lane_rcu_res') + bnd_rx('lane_rcu_res').
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_LANE = 7;

  // Lane-local bypass (A-59): a dependent lane op may issue this many cycles after its producer, measured issue to dependent issue. Producer and dependant execute at the same lane index and both cross ccv_ooe_rcu_issue and ccv_rcu_lane_ops, so the links cancel and none enters it; the floorplan cannot change it. Applies only where the scheduler marks the pair bypassable: dependants of cross-lane ops wake at CCV_LAT_LANE, and a consumer takes it only if every use it makes of the producer is a lane operand (A-62, Q-55). The lane forwards the value; RCU names it with operand_byp on ccv_rcu_lane_ops (TI-8).  Requires: CCV_LAT_LANE_BYP < CCV_LAT_LANE.
  // PROVISIONAL -- decided by: LANE per-block session
  localparam int CCV_LAT_LANE_BYP = 4;

  // Contracted latency of a lane dp2 (dp2.bf16, dp2.f16): CCV_LAT_LANE plus the dp2-only stage E2a, so it follows the lane's links as CCV_LAT_LANE does. OOE's wake gives dp2 its own lat_class with this as its full latency, and RCU's tracker reads the PRF for a dp2 producer at it (OA 790 (3)).  Derived: = CCV_LAT_LANE + 1.
  // PROVISIONAL -- decided by: LANE per-block session
  localparam int CCV_LAT_LANE_DP2 = 8;

  // A lane dp2's fastest bypass point, issue to dependent issue: CCV_LAT_LANE_BYP plus the dp2-only stage E2a. Its bypass group is FP, so the pair penalties add to it as for an FP producer (OA 790 (3)), and RCU's bypass window opens at it for a dp2 producer.  Derived: = CCV_LAT_LANE_BYP + 1.  Requires: CCV_LAT_LANE_DP2_BYP < CCV_LAT_LANE_DP2.
  // PROVISIONAL -- decided by: LANE per-block session
  localparam int CCV_LAT_LANE_DP2_BYP = 5;

  // How far back a lane's bypass reaches, in bits: a forwarded result is named by its slot: its age, the cycles between the producer's and the dependant's arrival at the lane, less the forward point of the producer's class (RA-285). The lane forwards ages CCV_LAT_LANE_BYP up to CCV_LAT_LANE - 2; at CCV_LAT_LANE - 1 RCU's register file read serves the value (RA's count, AR's rev 288). A dp2 producer forwards ages CCV_LAT_LANE_DP2_BYP up to CCV_LAT_LANE_DP2 - 2, so the width is taken over both classes' windows (AR 629, RA-285). The links stretch the window: stages on either lane channel delay the write-back but not the dependant, so this follows params/links.json through CCV_LAT_LANE.  Derived: = max(1, clog2(max(CCV_LAT_LANE - CCV_LAT_LANE_BYP, CCV_LAT_LANE_DP2 - CCV_LAT_LANE_DP2_BYP))).
  // PROVISIONAL -- decided by: generated
  localparam int CCV_P_W_LANE_BYP_AGE = 2;

  // One bypass select on ccv_rcu_lane_ops, per operand port and per section, LSB first: [0] forward, [clog2(CCV_SECTIONS):1] the producer's lead section, then its slot: its age less its class's forward point, CCV_LAT_LANE_BYP or, for a dp2 producer, CCV_LAT_LANE_DP2_BYP (RA-285). With [0] clear the section's byte of that port is the value RCU read.  Derived: = 1 + clog2(CCV_SECTIONS) + CCV_P_W_LANE_BYP_AGE.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_P_W_LANE_BYP_SEL = 5;

  // CCV_FOOT_MIN for bypass_group 0, integer: the fewest sections an integer op claims. Its footprint is the union of its operands' sections, widened to this.  Requires: CCV_P_FOOT_MIN_INT <= CCV_SECTIONS.
  // PROVISIONAL -- decided by: LANE per-block session
  localparam int CCV_P_FOOT_MIN_INT = 1;

  // CCV_FOOT_MIN for bypass_group 1, floating point: one section, so 8-bit FP runs four to a lane, at the integer rate (DA's response IS-7). The ISA defines the formats (section 4's FP operations read their format codes against the operand's chwidth, so at 8 bits they are E4M3 and E5M2 and at 4 bits E2M1); the one-section minimum is Daniel's decision (DA's response IS-7), not the ISA's (IS-11). Daniel's decision, a bet that more FP8 is the trend: LANE shares the wide shifters and adders of the 32-bit mantissa path, so the cost is mostly exponent logic. AR's recommendation of 2 was overruled. It binds only below an op's own width: FP16 and BF16 span two sections anyway. OI's fp8-self sweep measures 1.93x over fp32 at 1 (639 cycles, four warps, at the defaults of 2026-10-19; OI's response IS-9). The run of 2026-10-09 gave 2.04x at 1 against 1.47x at 2. The done pool does not grow with it while FP shares the lane's latency class (CCV_DONE_SLOTS).  Requires: CCV_P_FOOT_MIN_FP <= CCV_SECTIONS.
  // PROVISIONAL -- decided by: Daniel, on IS-7
  localparam int CCV_P_FOOT_MIN_FP = 1;

  // CCV_FOOT_MIN for bypass_group 2, address calculation: counted in MIU pipes, not lane sections. A memop's footprint is the pipes at its data position, widened to this.  Requires: CCV_P_FOOT_MIN_ADDR <= CCV_MIU_PIPES.
  // PROVISIONAL -- decided by: MIU per-block session
  localparam int CCV_P_FOOT_MIN_ADDR = 1;

  // CCV_FOOT_MIN for bypass_group 3, the SFU: every section, so a narrow SFU op runs full width and selects its narrow operand by position (OA-15).  Requires: CCV_P_FOOT_MIN_SFU <= CCV_SECTIONS.
  // PROVISIONAL -- decided by: LANE per-block session
  localparam int CCV_P_FOOT_MIN_SFU = 4;

  // CCV_FOOT_MIN for bypass_group 4, warp-collective: 0, since these execute in RCU and take R only.
  // PROVISIONAL -- decided by: RCU per-block session
  localparam int CCV_P_FOOT_MIN_COLLECTIVE = 0;

  // CCV_FOOT_MIN for bypass_group 5, predicate: 0, since predicate logic executes in RCU and takes R only.
  // PROVISIONAL -- decided by: RCU per-block session
  localparam int CCV_P_FOOT_MIN_PRED = 0;

  // Slots on ccv_rcu_ooe_done, a free pool, derived from the pipe list (pipes in this file; RA-16 (a)): 4 + 1 + 2, as CCV_SECTIONS // CCV_P_FOOT_MIN_INT + CCV_SECTIONS // CCV_P_FOOT_MIN_SFU + 2 gave before it. Dones arrive at fixed latency from ops issued in different cycles, so they stack by latency class: the most that can land in one cycle is the sum over the fixed-latency pipes of each pipe's issues a cycle. The lane class takes as many as the sections hold at the integer minimum, the SFU as many at its minimum, and R's two classes (RCU-only at CCV_LAT_RCU, warp-collective at CCV_LAT_COLLECTIVE) one each: 4 + 1 + 2. Memops complete on ccv_miu_ooe_cmpl (OI-4). The lane term counts results per section per fixed-latency class, not per unit, so FP's minimum adds no term while FP shares the lane's latency class: select gives a section to one op a cycle, so an FP op and an integer op in one section cannot complete together. A latency class of its own for FP would add CCV_SECTIONS // CCV_P_FOOT_MIN_FP here (four slots), a bank write port per section, and a lat_class code of its own (OA's response IS-7).  Derived: = done_slots().
  // PROVISIONAL -- decided by: LANE per-block session
  localparam int CCV_DONE_SLOTS = 7;

  // The one slot of ccv_rcu_ooe_done that R's RCU-only latency class completes on (CCV_LAT_RCU: branch, ret, barrier arrive and wait, and the predicate logic, pmov and movi that RCU executes alone), and that no other class takes. R issues one op a cycle and the class has one fixed latency, so at most one such done lands a cycle: one slot, never contended, and one outcome register in OOE rather than one per slot. branch_taken, branch_mask and aux are defined only on it. The other classes take the lowest free of the rest, which CCV_DONE_SLOTS sizes for them: four lane, one SFU, one warp-collective. One name for OOE, the RCU stub and the checks, so none can disagree with a constant (OA's response OI-93).  Derived: = CCV_DONE_SLOTS - 2.
  // PROVISIONAL -- decided by: OOE architect
  localparam int CCV_DONE_SLOT_RCU = 5;

  // GPR write ports on each RCU PRF bank, derived from the pipe list (pipes in this file): one per GPR write pipe, lane (LW), SFU (SW), load (MW) and R (RW). The collectives run in R and write at A+2, as RCU-only ops do, so they share RW: the RCU stub checks that every R-pipe class writes at A+2 (call's link and every collective mode), and a class that wrote at another offset would need a port of its own. Whether to fold to 3 is Daniel's, with Phase 1's figures (RA-29).  Derived: = gpr_write_ports().
  // PROVISIONAL -- decided by: RCU per-block session
  localparam int CCV_PRF_GPR_WRITE_PORTS = 4;

  // Bypass penalty within one group (integer to integer, FP to FP, SFU to SFU): cycles after the producer's fastest bypass point, CCV_LAT_LANE_BYP for a lane producer.
  // PROVISIONAL -- decided by: LANE per-block session (register OA-4)
  localparam int CCV_LAT_BYP_PEN_SAME = 0;

  // Bypass penalty from integer to FP and from FP to integer, in cycles after the producer's fastest bypass point, capped at the PRF read.
  // PROVISIONAL -- decided by: LANE per-block session (register OA-4)
  localparam int CCV_LAT_BYP_PEN_INT_FP = 2;

  // Bypass penalty from integer or FP to SFU and from SFU to integer or FP, in cycles after the producer's fastest bypass point, capped at the PRF read. A lane producer's wake for an SFU consumer lands at CCV_LAT_LANE_BYP + CCV_LAT_BYP_PEN_SFU, held by the require to no earlier than CCV_LAT_LANE - 1, the cycle the PRF read's wake lands (RA-253; OA's response OI-16). The derive keeps OA-4's 3 and grows with CCV_LAT_LANE past 8 (a split's repeater stages), so the require holds wherever CCV_LAT_LANE settles; the bare CCV_LAT_LANE - 1 - CCV_LAT_LANE_BYP comes with the CCV_LAT_LANE 8 row. SFU's own fastest bypass point is not yet named (OA proposes CCV_LAT_SFU_BYP, for DA); until it is, an SFU producer wakes every consumer at CCV_LAT_SFU.  Derived: = max(3, CCV_LAT_LANE - 1 - CCV_LAT_LANE_BYP).  Requires: CCV_LAT_LANE_BYP + CCV_LAT_BYP_PEN_SFU >= CCV_LAT_LANE - 1.
  // PROVISIONAL -- decided by: LANE per-block session (register OA-4)
  localparam int CCV_LAT_BYP_PEN_SFU = 3;

  // The SFU's latency with abutted links and no boundary flops, as CCV_LAT_LANE_BASE is the lane's: the blocks' own time only. A placeholder until a LANE session confirms it.
  // PROVISIONAL -- decided by: LANE per-block session; AR's revs 300 and 301 (re:RI-16)
  localparam int CCV_LAT_SFU_BASE = 12;

  // Full latency of lat_class 4, the SFU (rcp, rsqrt, sqrt, ex2, lg2, sin, cos, rcp.u32): issue to the result readable in the PRF, counted as CCV_LAT_LANE is: base plus each lane crossing's repeater stages and bnd_rx (AR's revs 300 and 301 (re:RI-16)). 12 at the defaults (RA's rev 95: ccv_lane_rcu_res's end at RCU zero-cycle). RCU's kill drain follows it (2 + the issue link's stages and bnd_rx + this + 1 + the done link's: 16 at the defaults, its issue end flopped; 17 before RA's rev 95), derived, never written as a number (AR's rev 288).  Derived: = CCV_LAT_SFU_BASE + link_n('rcu_lane_ops') + bnd_rx('rcu_lane_ops') + link_n('lane_rcu_res') + bnd_rx('lane_rcu_res').
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_SFU = 12;

  // RCU's kill drain: the cycles from kill_valid landing at RCU until RCU may raise kill_ack (the level of RA-23, AR's rev 264), so long that everything RCU accepted before the kill has finished as scheduled and its done has landed in OOE. RCU keeps no warp identity, so it searches for nothing: a counter of about 5 bits, loaded with this, and its quiescence is the count expired, no demotion row of a killed warp left to send, and no command, map or restore row held for one (AR's rev 264). 2 (the kill flopped, CG-5 and RST-1, and the last accepted issue) + the issue crossing's repeater stages and bnd_rx + CCV_LAT_SFU, the longest class + 1 + the done crossing's: 15 at the defaults, ccv_ooe_rcu_issue's end at RCU zero-cycle (bnd_rx 0; RA-43, AR's rev 329), 16 while it was flopped.  Derived: = 2 + link_n('ooe_rcu_issue') + bnd_rx('ooe_rcu_issue') + CCV_LAT_SFU + 1 + link_n('rcu_ooe_done') + bnd_rx('rcu_ooe_done').
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_RCU_KILL_DRAIN = 15;

  // Full latency of lat_class 5, the warp-collective ops RCU executes (shfl, vote, ballot, unballot): issue to the result readable in the PRF. Cross-lane, so nothing bypasses from them (A-59). A placeholder until an RCU session confirms it.
  // PROVISIONAL -- decided by: RCU per-block session
  localparam int CCV_LAT_COLLECTIVE = 5;

  // Contracted L1 hit latency, from the cycle MIU holds both the memop and its address from RCU (A-61) to the hit's completion: base plus the MIU-to-DCU stages out and back (A-48) and each flopped receiving end's cycle (bnd_rx, AR's revs 300 and 301 (re:RI-16)). A hit's data leaves on ccv_miu_rcu_data at exactly this cycle and its completion on ccv_miu_ooe_cmpl CCV_LAT_L1_ECC cycles later: the data at L1_HIT, the completion at L1_HIT + L1_ECC (A-46, A-47 amended by AR 368); no completion then is the miss indication.  Derived: = CCV_LAT_L1_HIT_BASE + link_n('miu_dcu_req') + bnd_rx('miu_dcu_req') + link_n('dcu_miu_rsp') + bnd_rx('dcu_miu_rsp').
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_L1_HIT = 8;

  // RCU's time from the issue's landing to its address operands leaving on ccv_rcu_miu_addr: the PRF read and the output flop, RCU's own time only. A boundary flop on the issue end would be the crossing's bnd_rx, counted in CCV_LAT_L1_WAKE and CCV_LAT_L1_CMPL, never in this base (AR's revs 300 and 301 (re:RI-16)); since RA-43 the end is zero-cycle, bnd_rx(ccv_ooe_rcu_issue) 0 (AR's rev 332). 1 is PF-47 (docs/perf-register.md), reapplied at AR's rev 351 and confirmed by RA's rev 145, which takes CCV_LAT_L1_WAKE to 13 and CCV_LAT_L1_CMPL to 14 (AR rev 301; 14 with RA-43, AR rev 332). It was 5, a placeholder (Daniel, 2026-10-08, register OA-5). Tunable: RCU's session confirms or moves it.
  // PROVISIONAL -- decided by: AR's rev 351 (PF-47 reapplied), RA's rev 145
  localparam int CCV_LAT_RCU_ADDR_BASE = 1;

  // RCU's issue-to-address time (A-61). Inside RCU, so no link and no boundary flop enters it; the crossings either side, bnd_rx included, are counted where it is used (AR's rev 301: counted here as well, CCV_LAT_L1_WAKE and CCV_LAT_L1_CMPL would take the issue flop twice, 18 and 20).  Derived: = CCV_LAT_RCU_ADDR_BASE.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_RCU_ADDR = 1;

  // Issue to the earliest issue of an L1-hit load's dependant (A-57, A-61). MIU starts when it holds both the memop and the address from RCU, the max of the two paths from OOE's issue; the hit's data then crosses to RCU, and the dependant's own issue crosses ccv_ooe_rcu_issue, which is subtracted. When the address path binds, the issue crossing cancels. Each crossing is CCV_LAT_HOP + link_n + bnd_rx (AR's revs 300 and 301 (re:RI-16)).  Derived: = max(CCV_LAT_HOP + link_n('ooe_miu_memop') + bnd_rx('ooe_miu_memop'), CCV_LAT_HOP + link_n('ooe_rcu_issue') + bnd_rx('ooe_rcu_issue') + CCV_LAT_RCU_ADDR + CCV_LAT_HOP + link_n('rcu_miu_addr') + bnd_rx('rcu_miu_addr')) + CCV_LAT_L1_HIT + CCV_LAT_HOP + link_n('miu_rcu_data') + bnd_rx('miu_rcu_data') - (CCV_LAT_HOP + link_n('ooe_rcu_issue') + bnd_rx('ooe_rcu_issue')).
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_L1_WAKE = 14;

  // Cycles from MIU holding a memop's payload (ccv_ooe_miu_memop) to holding its address payload (ccv_rcu_miu_addr): the address path less the memop path, the two terms of the max in CCV_LAT_L1_WAKE's derive. miu_pair loads the A1 memop fields from the MQ entry at H-1, so it must be at least 1 (a lag of 0 would need the memop captured straight into A1). miu_pair takes it as a module parameter defaulting to this value (MI-18).  Derived: = (CCV_LAT_HOP + link_n('ooe_rcu_issue') + bnd_rx('ooe_rcu_issue') + CCV_LAT_RCU_ADDR + CCV_LAT_HOP + link_n('rcu_miu_addr') + bnd_rx('rcu_miu_addr')) - (CCV_LAT_HOP + link_n('ooe_miu_memop') + bnd_rx('ooe_miu_memop')).  Requires: CCV_LAT_MIU_PAIR_LAG >= 1.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_MIU_PAIR_LAG = 3;

  // The flopped syndrome stages between an L1 hit's data leaving MIU and its completion being decided (AR 368). A term of its own, not folded into CCV_LAT_L1_HIT_BASE, so the data's time and the completion's stay distinct; 0 if DCU ever checks before launch. The data lands at CCV_LAT_L1_HIT and is speculative until its completion; a load whose syndrome is non-zero gets no completion then (the miss indication) and its corrected data later. Tunable: MA's to move.  Requires: CCV_LAT_L1_ECC >= 0.
  // PROVISIONAL -- decided by: AR 368, OA 426 (priced by OI-162); MA's count
  localparam int CCV_LAT_L1_ECC = 1;

  // Issue to OOE holding an L1 hit's completion (A-57, A-61): when OOE learns hit or miss, which sets the cancel shadow. Same start as CCV_LAT_L1_WAKE, then CCV_LAT_L1_ECC syndrome stages after the hit's data leaves (AR 368, OA 426: 14 to 15), then the completion's crossing back to OOE. Each crossing is CCV_LAT_HOP + link_n + bnd_rx (AR's revs 300 and 301 (re:RI-16)).  Derived: = max(CCV_LAT_HOP + link_n('ooe_miu_memop') + bnd_rx('ooe_miu_memop'), CCV_LAT_HOP + link_n('ooe_rcu_issue') + bnd_rx('ooe_rcu_issue') + CCV_LAT_RCU_ADDR + CCV_LAT_HOP + link_n('rcu_miu_addr') + bnd_rx('rcu_miu_addr')) + CCV_LAT_L1_HIT + CCV_LAT_L1_ECC + CCV_LAT_HOP + link_n('miu_ooe_cmpl') + bnd_rx('miu_ooe_cmpl').
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_L1_CMPL = 16;

  // MIU's stages from holding both the memop and its address to the no-hit leaving on ccv_miu_ooe_cmpl_hint: the address stage's decision from the address alone (OA 410) and its output flop. 2 is the count that gave OA 410's I+13 at CCV_LAT_RCU_ADDR_BASE 5; confirmed by MA rev 56; provisional with MIU's Phase 1 model.
  // PROVISIONAL -- decided by: MA rev 56 (re:AR 353 (2))
  localparam int CCV_LAT_MIU_NOHIT_A2 = 2;

  // Issue to a no-hit's payload landing on ccv_miu_ooe_cmpl_hint (OA 410); its valid is a cycle earlier. MIU's address stage decides the no-hit from the address alone, so it starts where CCV_LAT_L1_WAKE does, from the max of the memop's and the address's paths, then CCV_LAT_MIU_NOHIT_A2 stages and the hint's crossing back to OOE. 13 at CCV_LAT_RCU_ADDR_BASE 5 (OA 410's I+13), 9 at PF-47's base 1. The require keeps OA 410's flop at payload and clear the next cycle ahead of the speculative wake, so a latency change that would land the no-hit with the wake fails here, not in a unit test (AR 353 (1)); the margin 2 is OOE's, measured exactly (OA 416: a flop at the payload and the clear the next cycle; nothing in OOE assumes I+13).  Derived: = max(CCV_LAT_HOP + link_n('ooe_miu_memop') + bnd_rx('ooe_miu_memop'), CCV_LAT_HOP + link_n('ooe_rcu_issue') + bnd_rx('ooe_rcu_issue') + CCV_LAT_RCU_ADDR + CCV_LAT_HOP + link_n('rcu_miu_addr') + bnd_rx('rcu_miu_addr')) + CCV_LAT_MIU_NOHIT_A2 + CCV_LAT_HOP + link_n('miu_ooe_cmpl_hint') + bnd_rx('miu_ooe_cmpl_hint').  Requires: CCV_LAT_L1_NOHIT + 2 <= CCV_LAT_L1_WAKE.
  // PROVISIONAL -- decided by: AR 353, AR 354; margin OA 416; A2 MA rev 56
  localparam int CCV_LAT_L1_NOHIT = 9;

  // After a miss, from the completion's arrival at OOE to the dependant's earliest select (OA's response OI-26). Two parts. The data's crossing, less the completion's and the dependant's own issue crossing, plus one cycle for the read, so the dependant reaches RCU no sooner than the data (OI-13): MIU sends the data to RCU and the completion to OOE over different links. Plus 1: the wake is driven by the completion's arrival rather than a timer, so it cannot be raised a cycle early and reaches the ready stage a cycle after a timed wake would (OA-1). 1 with abutted links. CCV_LAT_L1_WAKE makes the same correction for a hit. PF-11, aligning the two at MIU, would remove it. Replaces the delay the OOE model derives from the wiring.  Derived: = max(0, CCV_LAT_HOP + link_n('miu_rcu_data') + bnd_rx('miu_rcu_data') - (CCV_LAT_HOP + link_n('miu_ooe_cmpl') + bnd_rx('miu_ooe_cmpl')) - (CCV_LAT_HOP + link_n('ooe_rcu_issue') + bnd_rx('ooe_rcu_issue')) + 1) + 1.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_LAT_L1_MISS_WAKE = 1;

  // MIU's pass-through for a refill: from the valid of the refill's last response on ccv_dcu_miu_rsp to its completion's valid on ccv_miu_ooe_cmpl (and its data's on ccv_miu_rcu_data). Two in the stub: the response's payload lands a cycle after its valid, and the completion launches on it. MIU's spec names it (Mechanisms).
  // PROVISIONAL -- decided by: MIU per-block session
  localparam int CCV_LAT_MIU_FILL = 2;

  // A refill notice's lead: its payload lands on ccv_dcu_miu_fill_ntc exactly this many cycles before its refill's valid on the same slot of ccv_dcu_miu_rsp. MIU's pass-through plus the hint's lead, so MIU can hint the completion CCV_LAT_CMPL_HINT cycles ahead of it. DCU reserves the slot and its credit for that cycle (DCU spec, Internals).  Derived: = CCV_LAT_CMPL_HINT + CCV_LAT_MIU_FILL.
  // PROVISIONAL -- decided by: with CCV_LAT_MIU_FILL
  localparam int CCV_LAT_FILL_NOTICE = 4;

  // SPM's time for a memop's first pass: from the request's arrival at SPM to its response leaving, the resolver's bank select and then the array read into the output flop. A pass serves one word a bank; lanes naming one word share it (a broadcast on a read, merged bytes on a write), so only distinct words in a bank cost passes. The resolver issues one pass a cycle into the banks, so each further pass costs 1 more, pipelined behind the first, and conflict_serialization says how many cycles a pass waited for the resolver. The two crossings are counted outside SPM. A .shared load completes only when its data are back, and wakes nothing early (A-46). Provisional: the SPM session confirms.
  // PROVISIONAL -- decided by: SPM per-block session
  localparam int CCV_LAT_SPM_BASE = 2;

  // Physical GPRs: one global pool, allocated by OOE's free lists (RAU allocates none; A-30). Each tier-1 slot, occupied or not, reserves its 16 architectural registers plus CCV_P_REN_FLOOR, so 64 of the 192 are architectural and 128 rename.  Requires: CCV_P_PHYS_REGS > CCV_TIER1_WARPS * CCV_GPRS.
  // PROVISIONAL -- decided by: OOE and RCU per-block sessions
  localparam int CCV_P_PHYS_REGS = 192;

  // Follows CCV_P_PHYS_REGS. One index past the pool is reserved for the hardwired zero register (A-64, A-67), so the width covers CCV_P_PHYS_REGS + 1 entries.  Derived: = clog2(CCV_P_PHYS_REGS + 1).
  // PROVISIONAL -- decided by: OOE and RCU per-block sessions
  localparam int CCV_P_W_PHYS_REG = 8;

  // Physical predicate file depth. The resident warps' architectural predicates alone fill CCV_TIER1_WARPS x 4 = 16 entries, so the file must be deeper or rename has no free register to allocate and the first predicate write never renames (arch open A-21; it was 16). 48 is the GPR file's ratio, 3x architectural (192 against 64), as a placeholder.  Requires: CCV_P_PRED_REGS > CCV_TIER1_WARPS * CCV_PREDS.
  // PROVISIONAL -- decided by: RCU per-block session
  localparam int CCV_P_PRED_REGS = 48;

  // Resident CTAs, bounded by scratchpad allocation.
  // PROVISIONAL -- decided by: RAU per-block session
  localparam int CCV_P_MAX_CTA = 8;

  // Width of ccv_cru_rau_cfg's demotion_threshold, the period of RAU's fallback demotion in cycles (CCV_DEMOTION_THRESHOLD; WA-16 (3), AR 471). A 16-bit CSR: WA proposes 2,048 once OI's run sets it.  Requires: CCV_DEMOTION_THRESHOLD < 2 ** CCV_W_DEMOTION_THRESHOLD.
  // PROVISIONAL -- decided by: RAU per-block session
  localparam int CCV_W_DEMOTION_THRESHOLD = 16;

  // Width of the CTA table's drain_wait count (RAU spec, Tables): RAU counts CCV_LAT_HOP + CCV_LAT_DRAIN_SLACK cycles from a CTA's last exit before it reads the slot's bit of ccv_miu_rau_drain (WA-24 (7), MA), so the count holds 0 to that many.  Derived: = clog2(CCV_LAT_HOP + CCV_LAT_DRAIN_SLACK + 1).
  // PROVISIONAL -- decided by: RAU per-block session, with CCV_LAT_DRAIN_SLACK
  localparam int CCV_P_W_DRAIN_WAIT = 2;

  // The most cycles from a bulk discard landing at MIU to the payload of the last replay completion it causes (MI-96), in the form of CCV_MIU_KILL_CMPL_BOUND since the memop credit frees at the return record (PF-55 option B; MA-64, OA 614): the discard flopped and its first completion formed (4); every memop-queue entry of the slot (CCV_MEMOP_CREDITS); every memop in flight with a record (CCV_MIU_MEMOPS_INFLIGHT), which the record-freed credit lets outnumber the queue; and a memop whose address is still on its way from RCU at the discard, which replays when it lands, MIU's term by MA's ruling (CCV_LAT_MIU_PAIR_LAG; MA re MI-96). Late completions also wait on ccv_miu_ooe_cmpl's credits, which miu_late counts two cycles old, so a slot sends CCV_CREDIT_DEPTH (its credits on that channel) and then waits out the credit round trip, the credit loop plus the channel's link stages both ways and its receiving boundary flop (4 with none): the hold term is that round trip for every full group of credits after the first of N, the four terms above less the first (MA re:MI-174). 45 at 8 records, 189 at 80; 25 and 97 before the hold term, 17 before credit-at-record. MI's model asserts each replay within it, with the control replay-late. A term of OOE's CCV_OOE_KILL_ACK_BOUND and CCV_OOE_DRAIN_BOUND (OA 587), which follow it with no other edit (OA 614).  Derived: = 4 + CCV_MEMOP_CREDITS + CCV_MIU_MEMOPS_INFLIGHT + CCV_LAT_MIU_PAIR_LAG + (CCV_RT_ABUT + CCV_CREDIT_TURNAROUND + 2 * link_n('miu_ooe_cmpl') + bnd_rx('miu_ooe_cmpl')) * (((CCV_MEMOP_CREDITS + CCV_MIU_MEMOPS_INFLIGHT + CCV_LAT_MIU_PAIR_LAG) - 1) // CCV_CREDIT_DEPTH).
  // PROVISIONAL -- decided by: MIU model session, until miu_out's RTL confirms it (arch then, once CCV_MEMOP_CREDITS is)
  localparam int CCV_MIU_DISCARD_BOUND = 45;

  // The most cycles from kill_valid landing at MIU to the last completion of a killed warp's masked memops (MA-62): OOE drops kill discard (OA 589 (10)), so MIU completes every masked memop at landing, one a cycle on ccv_miu_ooe_cmpl ahead of live ones: the kill flopped and the first completion formed (4); every memop-queue entry of the slot (CCV_MEMOP_CREDITS); every memop in flight with a record (CCV_MIU_MEMOPS_INFLIGHT); and an address still on its way from RCU (CCV_LAT_MIU_PAIR_LAG). 25 at 8 records, 97 at 80. It replaces CCV_MIU_DISCARD_BOUND in CCV_MIU_KILL_QUIESCE (and in OOE's kill-ack bound once that is a param); CCV_MIU_DISCARD_BOUND stays for the demotion's bulk discard (OA 597). MI asserts it (bin kill_cmpl_peak; controls drop-held-store-cmpl and delay-to-bound+1).  Derived: = 4 + CCV_MEMOP_CREDITS + CCV_MIU_MEMOPS_INFLIGHT + CCV_LAT_MIU_PAIR_LAG.
  // PROVISIONAL -- decided by: MIU architecture session, with its inputs (a derived value is never more settled than they are)
  localparam int CCV_MIU_KILL_CMPL_BOUND = 25;

  // The most cycles from kill_valid landing at MIU to MIU's kill_ack (MA-59): the ack waits for the killed warps' uncommitted memops to be freed, their pending readies and orphan counts to be cleared, and any killed atomic already past A1 to end its pass (two memory round trips at CCV_P_TIMEOUT_MEM, standing in for CCV_MEM_LAT_MAX), plus the killed warps' completions (CCV_MIU_KILL_CMPL_BOUND, MA-62, in place of the discard bound: OOE does no kill discard). MIU's ack also waits at least max(CCV_LAT_MEMOP_KILL_FLIGHT, CCV_LAT_READY_ACK_GAP) from kill_valid (MA rev 374), the MIU model's kill-flight knob, which joins this max once it is a param (TI-694). It does not wait for committed stores (MA-57's 24,620 did). MI asserts it in the model, with a control holding the ack past it. MIU's term in CCV_RAU_KILL_LIMIT.  Derived: = 2 * CCV_P_TIMEOUT_MEM + CCV_MIU_KILL_CMPL_BOUND.
  // PROVISIONAL -- decided by: MIU architecture session, with its inputs (a derived value is never more settled than they are)
  localparam int CCV_MIU_KILL_QUIESCE = 4121;

  // The most cycles from kill_valid landing at PCA to PCA's kill_ack (WA-27 (6)): one credit loop on its row channels (4 x CCV_CREDIT_DEPTH + 8, RI-85's 8-cycle restore loop under COMB) plus 4. PCA's term in CCV_RAU_KILL_LIMIT.  Derived: = 4 * CCV_CREDIT_DEPTH + 12.
  // PROVISIONAL -- decided by: RAU per-block session (PCA's model)
  localparam int CCV_PCA_KILL_ACK_BOUND = 28;

  // The most cycles of one restore, from its first valid on ccv_pca_rcu_mig to its last credit back, a restore queued behind another and a demotion beside it included (RA-213); PCA's model and RTL assert it (PI). Not counted from PCA's command, which includes RCU's pairing wait. The 8 is the restore credit loop under COMB (RI-85, RA 187). PI measured 80 worst at K = 4, 40 with R idle (774980f5); the derivation is in the PCA tab (rev 93).  Derived: = (CCV_MIGRATION_CYCLES - 1) * max(CCV_OOE_IDLE_R_K, cdiv(8, CCV_CREDIT_DEPTH)) + max(8, CCV_CREDIT_DEPTH * CCV_OOE_IDLE_R_K).
  // PROVISIONAL -- decided by: RAU architect (PCA's restore)
  localparam int CCV_PCA_RESTORE_BOUND = 80;

  // The most cycles from kill_valid landing at DEC to DEC's kill_ack (AR 480 (24); FA-23 (1), TI-847): the last instruction FET sent before its own landing of the same broadcast crosses ccv_fet_dec_instr, and DEC drops arrivals for warps in its held mask, with the mask landing a cycle after kill_valid, until it acks 3 cycles on. kill_valid is a broadcast net with no repeater stage (rtl/top), so it lands at FET and DEC in the same cycle and the broadcast adds no hop (FA re:FA-23). Replaces 2 x CCV_LAT_HOP + 4. DEC's term in CCV_RAU_KILL_LIMIT.  Derived: = CCV_LAT_HOP + link_n('fet_dec_instr') + bnd_rx('fet_dec_instr') + 3.
  // PROVISIONAL -- decided by: RAU per-block session, with DEC's
  localparam int CCV_DEC_KILL_ACK_BOUND = 5;

  // The most cycles from kill_valid landing at OOE to OOE sending the last killed warp's epoch_only notice on ccv_ooe_fet_redirect (OA 696, OI-409): a kill drops its warps' queued redirects and sends its notices first, one a cycle, so a tier-1 warp each plus the landing cycle; the model's figure, which OOE's RTL redirect queue (ooe_redir) matches. The require is OA 694's: no decode-queue credit for a killed warp lands at FET after its notice, since FET resets the warp's credits to full at the notice; with CCV_LAT_DECQ_CREDIT_DELAY's require the two crossings are equal. Feeds CCV_FET_KILL_ACK_BOUND.  Derived: = CCV_TIER1_WARPS + 1.  Requires: link_n('ooe_fet_decq_credit') + bnd_rx('ooe_fet_decq_credit') <= link_n('ooe_fet_redirect') + bnd_rx('ooe_fet_redirect').
  // PROVISIONAL -- decided by: OOE per-block session
  localparam int CCV_OOE_KILL_NOTICE_BOUND = 5;

  // OOE's own cycles in a demote's drain (OI-499 (1)): the cycles a warp spends in Demoting neither held nor waiting on a rewind, up to the drained send, worst 9 over 727 runs of OOE's model, doubled. The drained send follows the map send (OA 604), so the (SLOTS - 1) term OA asked for otherwise is already counted. The model's drain_fixed_max holds every run to it (a CHECK). A term of CCV_OOE_DRAIN_BOUND.
  // PROVISIONAL -- decided by: OOE per-block session (OA 587)
  localparam int CCV_OOE_DRAIN_FIXED = 18;

  // OOE's own cycles from kill_valid landing to its kill_ack, apart from the waits on MIU (OI-499 (1)): worst 8 over 727 runs of OOE's model, doubled. The model's kill_fixed_max holds every run to it (a CHECK). A term of CCV_OOE_KILL_ACK_BOUND.
  // PROVISIONAL -- decided by: OOE per-block session (OA 587)
  localparam int CCV_OOE_KILL_FIXED = 16;

  // The most cycles from OOE accepting a demote to its drained send (OA 587, OA 589 (2), OI-499 (2)): OOE's own cycles (CCV_OOE_DRAIN_FIXED); the warp's ROB to retire (CCV_P_ROB_DEPTH) and its decode queue to empty (CCV_P_DECQ); every tier-1 warp's ROB ahead of it at the retire port (CCV_P_ROB_DEPTH x CCV_TIER1_WARPS); MIU's replay completions (CCV_MIU_DISCARD_BOUND); two memory round trips at CCV_P_TIMEOUT_MEM, standing in for a memory latency bound; the register spill, four GPRs a beat (ceil(CCV_GPRS / 4)); and the send. OA 593's full-decode-queue liveness counter stays below it: OOE's model CHECKs that counter at 2 x CCV_P_TIMEOUT_MEM + CCV_OOE_DRAIN_FIXED, and check-kernel pins the corpus's worst (43) below 86. Feeds CCV_FET_MIG_WAIT_BOUND.  Derived: = CCV_OOE_DRAIN_FIXED + CCV_P_ROB_DEPTH + CCV_P_DECQ + CCV_P_ROB_DEPTH * CCV_TIER1_WARPS + CCV_MIU_DISCARD_BOUND + 2 * CCV_P_TIMEOUT_MEM + (CCV_GPRS + 3) // 4 + 1.
  // PROVISIONAL -- decided by: OOE per-block session (OA 587), with its inputs (a derived value is never more settled than they are)
  localparam int CCV_OOE_DRAIN_BOUND = 4359;

  // The most cycles from kill_valid landing at OOE to OOE's kill_ack (OA 587, OI-499 (2)): OOE's own cycles (CCV_OOE_KILL_FIXED), MIU's completions for the killed warps (CCV_MIU_DISCARD_BOUND, which OA 589 (10) keeps here as an upper bound; CCV_MIU_KILL_CMPL_BOUND is the tighter term once OA 596 settles it), and two memory round trips at CCV_P_TIMEOUT_MEM, standing in for a memory latency bound (OA 589 (1)). It joins CCV_RAU_KILL_LIMIT's maximum with the kill's hop and the ack's, as MIU's does (TI-685).  Derived: = CCV_OOE_KILL_FIXED + CCV_MIU_DISCARD_BOUND + 2 * CCV_P_TIMEOUT_MEM.
  // PROVISIONAL -- decided by: OOE per-block session (OA 587), with its inputs (a derived value is never more settled than they are)
  localparam int CCV_OOE_KILL_ACK_BOUND = 4157;

  // The most cycles FET waits from sending a demote to OOE's drained arriving (FA-10 (4), AR 484 (2)): OOE's drain (CCV_OOE_DRAIN_BOUND) plus the demote's hop and the drained's. FET's assertion and RAU's bin cite it.  Derived: = CCV_OOE_DRAIN_BOUND + 2 * CCV_LAT_HOP.
  // PROVISIONAL -- decided by: OOE per-block session (OA 587), with its inputs (a derived value is never more settled than they are)
  localparam int CCV_FET_MIG_WAIT_BOUND = 4363;

  // The most cycles from kill_valid landing at FET to FET's kill_ack (FA-23 (1), replacing FA-19's 2 x CCV_LAT_HOP + 2): FET keeps a killed slot's checkpoints until OOE's epoch_only notice (the Checkpoints contract, OA 436, AR 384), clears them at the notice and acks a cycle on, so OOE's notice bound plus the redirect's crossing plus 1. OOE and FET land the broadcast in the same cycle. FET's term in CCV_RAU_KILL_LIMIT.  Derived: = CCV_OOE_KILL_NOTICE_BOUND + CCV_LAT_HOP + link_n('ooe_fet_redirect') + bnd_rx('ooe_fet_redirect') + 1.
  // PROVISIONAL -- decided by: FET and DEC architecture session
  localparam int CCV_FET_KILL_ACK_BOUND = 8;

  // I-cache sets, a power of two (FET F15 (12)): with CCV_FET_ICACHE_WAYS 4 and CCV_P_LINE_BYTES 128, 64 KiB (FET F16 (13); fet_ic's timing and clock gating are held at 256 sets, 128 KiB, too), a derived size and no param of its own. A way fits inside the page offset, so the cache does not alias (the require's second term). Named as CCV_DCU_SETS is. A line is filled by ccv_mlc_fet_ifill_rsp, whose line_data is 8 * CCV_P_LINE_BYTES bits by its width rule, so the line and the fill are one figure.  Requires: (2 ** clog2(CCV_FET_ICACHE_SETS) == CCV_FET_ICACHE_SETS) * (CCV_FET_ICACHE_SETS * CCV_P_LINE_BYTES <= 2 ** CCV_L_PAGE_SHIFT) == 1.
  // PROVISIONAL -- decided by: FET and DEC architecture session
  localparam int CCV_FET_ICACHE_SETS = 128;

  // FET's v1 predictor, a flag (FET F17 (4)): 1, backward-taken forward-not-taken: a backward guarded branch is predicted taken at D, on the jump's adder and bubble, its checkpoint with pred_taken 1; a forward one not taken. 0 is uniform not-taken, for comparison runs only. FET's model reads it in place of its CCV_FET_PRED knob; the FET stub, the default host block until FI's M0, does not read it, so no gated run changes until then.  Requires: CCV_FET_PRED_BTFN <= 1.
  // PROVISIONAL -- decided by: FA-37: S1 -15.3% against uniform not-taken, past FA's 0.5% bar with D's NGD holding
  localparam int CCV_FET_PRED_BTFN = 1;

  // I-cache ways (FET F15 (12)), named as CCV_DCU_WAYS is.
  // PROVISIONAL -- decided by: FET and DEC architecture session
  localparam int CCV_FET_ICACHE_WAYS = 4;

  // FET's ITLB entries (FET F15 (12)). An entry is refilled over ccv_fet_mlc and stored as FET keeps it; CCV_L_W_ITLB_ENTRY, the refill's width, is MA's and stays 64.  Requires: (CCV_FET_ITLB_ENTRIES >= 4) * (CCV_FET_ITLB_ENTRIES <= 8) == 1.
  // PROVISIONAL -- decided by: FET and DEC architecture session
  localparam int CCV_FET_ITLB_ENTRIES = 8;

  // Bytes FET moves from the I-cache into its byte queue at once (FET F15 (12)).
  // PROVISIONAL -- decided by: FET and DEC architecture session
  localparam int CCV_FET_CHUNK_BYTES = 16;

  // I-cache accesses a line takes (FET F16 (11)): its SRAM banks are CCV_FET_CHUNK_BYTES wide (the macro's 128 data bits), and a bank holds CCV_FET_ICACHE_SETS x CCV_FET_ICACHE_WAYS chunks a line access. One access a line when such a bank already reaches CCV_MACRO_SRAM_MIN_BYTES, else two, each bank then holding two chunks of a line (16 KiB: 4 banks, 2 accesses; 64 KiB: 8 banks, 1 access). The require holds each bank within MACRO-1's range.  Derived: = 2 - (CCV_FET_ICACHE_SETS * CCV_FET_ICACHE_WAYS * CCV_FET_CHUNK_BYTES >= CCV_MACRO_SRAM_MIN_BYTES).  Requires: (CCV_FET_ICACHE_SETS * CCV_FET_ICACHE_WAYS * CCV_FET_CHUNK_BYTES * CCV_FET_ICACHE_LINE_ACCESSES >= CCV_MACRO_SRAM_MIN_BYTES) * (CCV_FET_ICACHE_SETS * CCV_FET_ICACHE_WAYS * CCV_FET_CHUNK_BYTES * CCV_FET_ICACHE_LINE_ACCESSES <= CCV_MACRO_SRAM_MAX_BYTES) == 1.
  // PROVISIONAL -- decided by: FET and DEC architecture session
  localparam int CCV_FET_ICACHE_LINE_ACCESSES = 1;

  // FET's byte queue, the bytes between the I-cache and the length decoder (FET F15 (12)): whole chunks, at least three.  Requires: ((CCV_FET_BYTEQ_BYTES // CCV_FET_CHUNK_BYTES) * CCV_FET_CHUNK_BYTES == CCV_FET_BYTEQ_BYTES) * (CCV_FET_BYTEQ_BYTES >= 3 * CCV_FET_CHUNK_BYTES) == 1.
  // PROVISIONAL -- decided by: FET and DEC architecture session
  localparam int CCV_FET_BYTEQ_BYTES = 48;

  // The most cycles from kill_valid landing at SYU to SYU's kill_ack, after its clear (AR 480 (24)). SYU's term in CCV_RAU_KILL_LIMIT.  Derived: = 2 * CCV_LAT_HOP + 4.
  // PROVISIONAL -- decided by: RAU per-block session, with SYU's
  localparam int CCV_SYU_KILL_ACK_BOUND = 8;

  // The most cycles from kill_valid landing at SPM to SPM's kill_ack (AR 480 (24)): a request SPM holds is at most CCV_CREDIT_DEPTH x CCV_SPM_BANKS passes, then the pipe and the hops. It never waits for zeroing (WA-8). SPM's term in CCV_RAU_KILL_LIMIT.  Derived: = CCV_CREDIT_DEPTH * CCV_SPM_BANKS + CCV_LAT_SPM_BASE + 2 * CCV_LAT_HOP.
  // PROVISIONAL -- decided by: RAU per-block session, with SPM's
  localparam int CCV_SPM_KILL_ACK_BOUND = 134;

  // The residency guard P: a restored warp is not demoted again until it has retired this many instructions since its restore (the RAU stub's CCV_RAU_P, 8). CRU sends it as ccv_cru_rau_cfg's progress_threshold (CCV_W_RETIRED_CNT bits); 0 turns the guard off.  Requires: CCV_PROGRESS_THRESHOLD < 2 ** CCV_W_RETIRED_CNT.
  // PROVISIONAL -- decided by: RAU per-block session
  localparam int CCV_PROGRESS_THRESHOLD = 8;

  // The reset value of RAU's 16-bit kill_limit CSR (AR 469 (18), no prescaler, WA-27 (9)): the cycles RAU waits for every kill ack before it escalates to a machine check (grid_evt killed, cause 2). The acks run in parallel, so it is twice the slowest receiver's bound (AR 480 (24)), doubled since a false escalation costs a machine check. OOE's (CCV_OOE_KILL_ACK_BOUND, with the kill's hop and the ack's; OI-499, TI-685) is the slowest today: 8,322 (8,250 on MIU's, CCV_MIU_KILL_QUIESCE, before OOE's joined; 8,234 before MA-62). FET's bound joins the maximum (FA-23 (1), TI-847). RCU's, CCV_LAT_RCU_KILL_DRAIN, is in the maximum (OA 598 (c), WA rev 62 (b)), far below.  Derived: = 2 * max(CCV_OOE_KILL_ACK_BOUND + 2 * CCV_LAT_HOP, max(CCV_MIU_KILL_QUIESCE + 2 * CCV_LAT_HOP, max(CCV_PCA_KILL_ACK_BOUND, max(CCV_SPM_KILL_ACK_BOUND, max(CCV_DEC_KILL_ACK_BOUND, max(CCV_FET_KILL_ACK_BOUND, max(CCV_SYU_KILL_ACK_BOUND, CCV_LAT_RCU_KILL_DRAIN))))))).  Requires: CCV_RAU_KILL_LIMIT < 2 ** 16.
  // PROVISIONAL -- decided by: RAU per-block session, from the receivers' kill bounds
  localparam int CCV_RAU_KILL_LIMIT = 8322;

  // Cycles of RAU's admission search, the same for every CTA (RAU spec, Admission; WA rev 65): one candidate a cycle against the intervals as they stand. The knob CCV_RAU_ADMIT_LAT (10), the admission latency WI's RTL must meet, is this search plus the cycle the CTA's messages go out (CCV_P_RAU_SEARCH_LEN + 1). A ready still in flight at a kill's ack (CCV_LAT_READY_ACK_GAP) must land within it (MA rev 374, TI-703).  Requires: CCV_LAT_READY_ACK_GAP < CCV_P_RAU_SEARCH_LEN.
  // PROVISIONAL -- decided by: RAU architecture session (WA)
  localparam int CCV_P_RAU_SEARCH_LEN = 9;

  // The cycle of RAU's admission search at which the finders read the intervals (WI-35; WA rev 93): their picks are taken at search cycle CCV_P_RAU_FIND_CYCLE, counted from 1, and confirmed still free when the search ends, so it lies within the search, 1 to CCV_P_RAU_SEARCH_LEN - 2 (WA-34, WA rev 102; the require, as one comparison: a product of the two distances is never positive inside). Only a WA row moves it, model and RTL in one commit. It is not a per-candidate cost (WI-20 (5) first read it so). The RAU model's kFindCycle.  Requires: (CCV_P_RAU_FIND_CYCLE - 1) * (CCV_P_RAU_FIND_CYCLE + 2 - CCV_P_RAU_SEARCH_LEN) <= 0.
  // PROVISIONAL -- decided by: RAU architecture session; moved only by a WA row
  localparam int CCV_P_RAU_FIND_CYCLE = 1;

  // The most demotions of one context RAU makes without a ready from MIU between them (WA's bound; MA-63, MA rev 377): each leaves a ready MIU owes the context, so MIU's per-context owed count holds 0 to this many (CCV_MIU_READY_OWED_W).
  // PROVISIONAL -- decided by: RAU architecture session (WA), RAU-owned
  localparam int CCV_P_RAU_UNREADY_DEMOTES = 2;

  // Width of MIU's per-context count of readies it owes RAU (MA-63, MA rev 377): 0 to CCV_P_RAU_UNREADY_DEMOTES, a context's unreadied demotions.  Derived: = clog2(CCV_P_RAU_UNREADY_DEMOTES + 1).
  // PROVISIONAL -- decided by: MIU architecture session, from CCV_P_RAU_UNREADY_DEMOTES
  localparam int CCV_MIU_READY_OWED_W = 2;

  // Grids RAU's table holds at once: an entry from RAU's accepted event on ccv_rau_cru_grid_evt until the grid's done (its last CTA exited); a grid with a launch error is dropped at intake and never holds one (WA-9 (1)). Equal to CCV_P_MAX_CTA for now, since a grid holds its entry while it has a CTA resident or to launch (WA-7 (3)). CRU's read-only free-entry CSR counts down on accepted and up on done (AR 468).  Requires: CCV_P_GRID_ENTRIES == CCV_P_MAX_CTA.
  // PROVISIONAL -- decided by: RAU per-block session
  localparam int CCV_P_GRID_ENTRIES = 8;

  // Follows CCV_P_MAX_CTA.
  // PROVISIONAL -- decided by: RAU per-block session
  localparam int CCV_P_W_CTA_SLOT = 3;

  // Physical address width at the coherent boundary.
  // PROVISIONAL -- decided by: MLC and EXB per-block sessions
  localparam int CCV_P_W_PA = 48;

  // Cache line size.
  // PROVISIONAL -- decided by: DCU and MLC per-block sessions
  localparam int CCV_P_LINE_BYTES = 128;

  // Widest immediate after format decode. Floor 32, set by identity rather than inherited: OOE substitutes srd #1's %ctaid (CCV_W_CTAID, 32) into this field at issue (Q-38), so it cannot shrink below that. It must also hold srd #2's %lanectx above the lane, CCV_P_W_DEV_CORE + CCV_W_WARP_ID + 5 bits (O-64; OA's response TI-33).  Requires: CCV_P_W_IMM >= max(2 * (CCV_P_W_PHYS_PRED + 1), CCV_P_W_DEV_CORE + CCV_W_WARP_ID + 5).
  // PROVISIONAL -- decided by: DEC per-block session
  localparam int CCV_P_W_IMM = 32;

  // Bits of the core's device-wide index in srd #2's %lanectx (ISA v1.9 O-64): ((core << CCV_W_WARP_ID) | hardware warp context) << 5 | lane, unique across the device, not only the core (IS's response TI-33). At least CCV_W_CORE_ID, one MLC's cores, which is the whole device today. OOE substitutes everything above the lane into the immediate, so the immediate must hold it (OA's response TI-33).  Requires: CCV_P_W_DEV_CORE >= CCV_W_CORE_ID.
  // PROVISIONAL -- decided by: TI (OA's and IS's responses TI-33)
  localparam int CCV_P_W_DEV_CORE = 2;

  // This core's index on the device, a per-instance strap OOE composes into srd #2's %lanectx (O-64). The top ties it off; 0 on a one-core build.  Requires: CCV_P_CORE_ID < 2 ** CCV_P_W_DEV_CORE.
  // PROVISIONAL -- decided by: TI (OA's response TI-33)
  localparam int CCV_P_CORE_ID = 0;

  // The device's lane contexts (ISA v1.9 O-64): every %lanectx is below it, so it is %lanectx's range, 2^(CCV_P_W_DEV_CORE + CCV_W_WARP_ID + 5). O-64's per-lane frame windows, local_base + %lanectx, are withdrawn by O-84 (IS-25, DA tab rev 97): a thread's O-30 frame now sits at the bottom of its O-83 region. O-69's interleaved spill space occupies windows local_base + CCV_LANE_CONTEXTS up to local_base + 3 * CCV_LANE_CONTEXTS, and O-83's run starts there, at local_base + srd #3 (%privoff = 3 * CCV_LANE_CONTEXTS). MIU forms a local-form address as ((local_base + CCV_LANE_CONTEXTS) << 16) + (ctx << 22) + 128*(b/4) + 4l + b%4, with ctx = %lanectx >> 5 = (CCV_P_CORE_ID << CCV_W_WARP_ID) | the warp's hardware context. ccv-sim takes it as -lane-contexts (tools/gen-oracle.sh); its own default, 1024, is one core's.  Derived: = 2 ** (CCV_P_W_DEV_CORE + CCV_W_WARP_ID + 5).
  // PROVISIONAL -- decided by: TI (IS's IS-19, adopted by DA 2026-10-23; OA's response IS-19)
  localparam int CCV_LANE_CONTEXTS = 4096;

  // The 64 KiB windows each thread's O-83 region spans: L = CCV_PRIV_WINDOWS * 64 KiB bytes. The run's base window is W = local_base + %privoff, aligned by the runtime to CCV_PRIV_WINDOWS. MIU interleaves a .global access when rbase(d) >> k == W >> k, d the lowest lane of the issue mask, forms each lane's b = ((rbase(l) - W) << 16) + (rindex(l) << scale) + disp, raises F-ADDR for b outside [0, L), and places lane l's byte at R(ctx) + 128 * (b / 4) + 4l + b % 4, R(ctx) = ((W + CCV_PRIV_WINDOWS) << 16) + ctx * 32 * L. The run's own windows [W, W + CCV_PRIV_WINDOWS) name logical offsets only, so an ordinary access there is F-ADDR. A thread's O-30 frame takes the region's bottom F bytes with R15 = W (O-84); F is the compiler's and the runtime's, never MIU's. ccv-sim takes it as -priv-windows (tools/gen-oracle.sh).  Requires: 2 ** clog2(CCV_PRIV_WINDOWS) == CCV_PRIV_WINDOWS.
  // PROVISIONAL -- decided by: IS's revs 164 and 170 (IS-24); DA tab rev 95 (option W)
  localparam int CCV_PRIV_WINDOWS = 1;

  // Outstanding-request timeout for local interfaces. Provisional BY CONSTRUCTION: N cannot be justified before contention data exists, so revising it is an expected Stage 4b output rather than a spec change.
  // PROVISIONAL -- decided by: Stage 4b, from contention data
  localparam int CCV_P_TIMEOUT_N = 32;

  // Outstanding-request timeout for the memory path. Must exceed worst-case DRAM latency.
  // PROVISIONAL -- decided by: MLC and EXB per-block sessions
  localparam int CCV_P_TIMEOUT_MEM = 2048;

  // Outstanding-message watchdog for a backpressured channel: one whose receiver's owner states that it may hold a message while something downstream stalls (schema: backpressure), and for a channel whose credits stand for a resource its receiver holds through a memory access (schema: credits_param; ccv_ooe_miu_memop, MA-5). A message waits behind at most CCV_CREDIT_DEPTH - 1 others in its slot, each released by at most one memory-length stall. A watchdog, not the liveness check: that is the kernel finishing, quiesced_at_end and the forward-progress guard. Each gate run reports every backpressured slot's measured maximum age, so a kernel near it is a sizing signal before it is a failure.  Derived: = CCV_CREDIT_DEPTH * CCV_P_TIMEOUT_MEM.
  // PROVISIONAL -- decided by: with CCV_P_TIMEOUT_MEM
  localparam int CCV_P_TIMEOUT_BP = 8192;

  // Outstanding-message watchdog for ccv_ooe_miu_memop, whose credit stands for an MIU queue entry (MA-5). Under DA rev 137 (MA-50; amended by MA-54, MA rev 313, MI-84) a miss's entry is held only until every line is sent to DCU and its last pass is past A2 (a record's last launch + 2, a non-record one-line miss's L1-contract cycle + 1), its outstanding lines then waiting in MIU's return records and miu_ids, and a hit's or a store's until its last completion; neither can take longer than the bound below, which still holds unchanged. A memop can wait behind the fills of every other entry of its slot: CCV_MEMOP_CREDITS entries of up to CCV_WARP_LANES lines each, fetched CCV_DCU_MSHR_PER_BANK at a time (one bank's miss buffers: a stream of one bank's lines, a 1 KiB stride, puts them all there; AR 421, MA-34), each round within CCV_P_TIMEOUT_MEM, the bound on any external latency (AR-410, re TI-531). So it is ceil(CCV_MEMOP_CREDITS x CCV_WARP_LANES / CCV_DCU_MSHR_PER_BANK) rounds of CCV_P_TIMEOUT_MEM, and it moves by itself when the memory timeout follows a real DRAM latency. The skeleton's testbench refuses any latency over CCV_P_TIMEOUT_MEM (its slow regions and CCV_TB_LATENCY). The corpus's holds must stay under it: every gate run fires response_within_n past it, and check-kernel's coremark128 line runs at CCV_TB_LATENCY=1000 so its hold passes CCV_P_TIMEOUT_BP. A watchdog and a sizing signal: each gate run reports the channel's longest credit hold (BPAGE). Before AR-410 it was CCV_MEMOP_CREDITS x CCV_P_TIMEOUT_MEM (20480, AR 350), which coremark128 nearly met only because its data sat in the testbench's 1000-cycle region by accident.  Derived: = ((CCV_MEMOP_CREDITS * CCV_WARP_LANES + CCV_DCU_MSHR_PER_BANK - 1) // CCV_DCU_MSHR_PER_BANK) * CCV_P_TIMEOUT_MEM.
  // PROVISIONAL -- decided by: with CCV_P_TIMEOUT_MEM
  localparam int CCV_P_TIMEOUT_MEMOP = 40960;

  // Outstanding-message watchdog for ccv_dec_ooe_uop. The decode queue holds DEC's uops while rename stalls, and rename stalls behind ccv_ooe_miu_memop's credits, each held up to CCV_P_TIMEOUT_MEMOP; a held uop waits at most until the oldest outstanding memop slot returns, plus OOE's issue latency, which is in the noise against it, so the two are taken equal (AR 352). CCV_P_TIMEOUT_BP (8192) was derived when a memop answered within CCV_P_TIMEOUT_MEM; under PF-47 coremark128 held a uop credit 8252 cycles. The held: chain upstream of memop was walked (AR 352 (2)): ccv_rau_rcu_mig and ccv_ooe_rcu_map are sent only once the warp holds no memop (OOE's map on a demotion after the drain, RAU's notice after ccv_ooe_rau_drained; a restore after its bounded allocate), ccv_miu_dcu_req is downstream of memop, and the fetch side holds no message (FET is paced by ccv_ooe_fet_decq_credit counts, and ccv_fet_dec_instr carries no credit), so none of them takes this bound. Provisional with CCV_P_TIMEOUT_MEMOP until MA's Phase 1.  Derived: = CCV_P_TIMEOUT_MEMOP.  Requires: CCV_P_TIMEOUT_UOP >= CCV_P_TIMEOUT_MEMOP.
  // PROVISIONAL -- decided by: with CCV_P_TIMEOUT_MEMOP
  localparam int CCV_P_TIMEOUT_UOP = 40960;

  // Predicate physical register index, sized by CCV_P_PRED_REGS (it was 8, addressing 256 entries against a 16-deep file). The predicate file is a SEPARATE namespace with its own RAT; sharing CCV_P_W_PHYS_REG would recouple two files that were deliberately split. One index past the pool is reserved for the hardwired zero predicate (A-64, A-67).  Derived: = clog2(CCV_P_PRED_REGS + 1).
  // PROVISIONAL -- decided by: Stage 4a -- OOE rename session sizes the predicate RAT
  localparam int CCV_P_W_PHYS_PRED = 6;

  // The hardwired zero GPR (A-64): the all-ones physical index, outside the pool. It reads zero in every lane and is never written, allocated or freed. At launch OOE maps all 16 architectural GPRs to it, so a launched warp needs no zeroing traffic; a demotion map may name it. Derived from the width, and required outside the pool, so a pool swept to a power of two widens the index instead of colliding with it (A-67).  Derived: = 2 ** CCV_P_W_PHYS_REG - 1.  Requires: CCV_P_PHYS_ZERO >= CCV_P_PHYS_REGS.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_P_PHYS_ZERO = 255;

  // The hardwired zero predicate (A-64): the all-ones predicate index, outside the pool, reading zero and never written. At launch OOE maps all 4 architectural predicates to it (A-67).  Derived: = 2 ** CCV_P_W_PHYS_PRED - 1.  Requires: CCV_P_PRED_ZERO >= CCV_P_PRED_REGS.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_P_PRED_ZERO = 63;

  // req_id on MIU -> SPM: correlates a response with its request. Per hop, never shared across hops, and not rob_tag (one instruction can be several transactions; FET has no ROB tag). Thirty-two outstanding scratchpad accesses, against about 28 in flight at full rate (MA-6, AR rev 344, MA-15; was 3 bits, eight).
  // PROVISIONAL -- decided by: the owning block's session, from its outstanding window
  localparam int CCV_P_W_REQ_MIU_SPM = 5;

  // req_id on MIU -> DCU: correlates a response with its request. Per hop, never shared across hops, and not rob_tag (one instruction can be several transactions; FET has no ROB tag). CCV_MIU_DCU_IDS, 160 outstanding cache accesses, inside 8 bits (MA-34, Daniel's B, DA rev 136; was 6 bits, sixty-four): hits alone hold about 24 at full rate (six cycles x four slots), and misses more, since hits and misses return at different times (MA-6, AR rev 344, MA-15; was 4 bits, sixteen, which capped lookups near 2.7 a cycle).
  // PROVISIONAL -- decided by: the owning block's session, from its outstanding window
  localparam int CCV_P_W_REQ_MIU_DCU = 8;

  // req_id on DCU -> MLC: correlates a response with its request. Per hop, never shared across hops, and not rob_tag (one instruction can be several transactions; FET has no ROB tag). 128 fills in flight, CCV_DCU_MSHR: 16 miss buffers in each of the 8 L1 banks, the id {bank, entry} (MA-34, Daniel's B, DA rev 136; was 4 bits, sixteen MSHRs).
  // PROVISIONAL -- decided by: the owning block's session, from its outstanding window
  localparam int CCV_P_W_REQ_DCU_MLC = 7;

  // req_id on FET -> MLC: correlates a response with its request. Per hop, never shared across hops, and not rob_tag (one instruction can be several transactions; FET has no ROB tag). Four instruction fills in flight.
  // PROVISIONAL -- decided by: the owning block's session, from its outstanding window
  localparam int CCV_P_W_REQ_FET_MLC = 2;

  // req_id on MLC -> EXB: correlates a response with its request. Per hop, never shared across hops, and not rob_tag (one instruction can be several transactions; FET has no ROB tag). MLC holds 2^7 DCU misses + 2^2 FET ifills = 132 to EXB, plus its writebacks, inside 256 ids (AR 417, AR 419; was 6 bits, the TL-C source-id width the tilelink_tlc sizing assumed). The read class measures MIU's and DCU's queues, so the id space must not be the cap it finds.  Requires: 2 ** CCV_P_W_REQ_MLC_EXB >= 2 ** CCV_P_W_REQ_DCU_MLC + 2 ** CCV_P_W_REQ_FET_MLC.
  // PROVISIONAL -- decided by: the owning block's session, from its outstanding window
  localparam int CCV_P_W_REQ_MLC_EXB = 8;

  // req_id on MLC -> DCU probe and its acknowledgement: correlates a response with its request. Per hop, never shared across hops, and not rob_tag (one instruction can be several transactions; FET has no ROB tag). Four probes in flight.
  // PROVISIONAL -- decided by: the owning block's session, from its outstanding window
  localparam int CCV_P_W_REQ_MLC_PROBE = 2;

  // Kill epoch, broadcast with kill_valid and echoed on every kill ack, so a late ack from a previous kill cannot satisfy the next one. One bit suffices while RAU has one kill in flight; two leaves room.
  // PROVISIONAL -- decided by: RAU session, from how many kills may overlap
  localparam int CCV_P_W_KILL_EPOCH = 2;

  // Fetch epoch, on ccv_ooe_fet_redirect and on every uop (ccv_fet_dec_instr, ccv_dec_ooe_uop; A-70). OOE advances a warp's epoch on every redirect, demotion and kill, and drops any arriving uop whose epoch is not current. A uop in flight from FET to OOE can see one epoch change per unresolved branch older than it (they resolve out of order, youngest first in the worst case: CCV_P_BR_CKPTS redirects) plus one demotion or kill, so 2^W must exceed CCV_P_BR_CKPTS + 1, or a uop that many epochs stale aliases the current epoch and executes as correct-path. At 2 bits the rule fails.  Derived: = clog2(CCV_P_BR_CKPTS + 2).  Requires: 2 ** CCV_P_W_FETCH_EPOCH > CCV_P_BR_CKPTS + 1.
  // PROVISIONAL -- decided by: generated
  localparam int CCV_P_W_FETCH_EPOCH = 3;

endpackage

// PRELIMINARY -- a width good enough to WIRE, for a field whose
// encoding is not decided at all. Referencing this package says
// more than that a number will move: the field's SHAPE may move,
// so code that pattern-matches on its contents is code that will
// be rewritten. The churn rating on each says how much.
//
// This tier exists so the skeleton can be wired end to end
// without anyone having to pretend the encodings are known.
package ccv_prelim_pkg;

  // The bound SYU sends on ccv_syu_cru_wait for an mwait whose own bound is 0 (none): ISA section 1's forward progress for a monitored wait no store ever wakes. A placeholder; an early wake is legal.
  // PRELIMINARY -- churn: MED
  localparam int CCV_MWAIT_BOUND = 65536;

  // PRF read bandwidth into the lanes, a budget line: four operand ports (three sources and the merge source) of 1,024 bits, one byte a section per lane, each byte from its own section bank. Sixteen survives only as a count of slice reads.  Derived: = (CCV_L_OPERANDS_PER_LANE + 1) * CCV_WARP_LANES * CCV_W_LANE_DATA.
  // PRELIMINARY -- churn: HIGH  (the FIELD may change shape, not just this number)
  localparam int CCV_L_PRF_LANE_READ_BITS = 4096;

  // bypass_group's width, on sched_attr and on ccv_ooe_rcu_issue.  Derived: = clog2(CCV_P_BYP_GROUPS).
  // PRELIMINARY -- churn: MED
  localparam int CCV_P_W_BYP_GROUP = 3;

  // Latency classes the scheduler distinguishes: the codes of sched_attr's 3-bit lat_class (0 RCU, 1 lane, 2 L1 load, 3 on completion, 4 SFU, 5 warp-collective, 6-7 spare). A class sets a producer's full latency; which consumers it may wake early is its bypass_group's (OI-16, Daniel's responses OA-4).
  // PRELIMINARY -- churn: MED
  localparam int CCV_P_LAT_CLASSES = 8;

  // Bypass groups: the codes of sched_attr's 3-bit bypass_group (0 integer, 1 floating point, 2 address calculation, 3 SFU, 4 warp-collective, 5 predicate, 6-7 spare), which index the bypass table both ways, byp[producer group][consumer group] (OI-16). A memop consumes as address calculation. A cell is a penalty in cycles after the producer's fastest bypass point, capped at the PRF read: in-unit CCV_LAT_BYP_PEN_SAME, integer and FP to each other CCV_LAT_BYP_PEN_INT_FP, integer or FP and SFU to each other CCV_LAT_BYP_PEN_SFU. Address-calculation, warp-collective and predicate consumers never bypass, nor does a warp-collective or predicate producer (A-59, A-62, V-48).
  // PRELIMINARY -- churn: MED
  localparam int CCV_P_BYP_GROUPS = 8;

  // Width of sched_attr on ccv_dec_ooe_uop: the scheduling attributes DEC decodes so OOE never decodes opcode (A-66). Layout, MSB first: serial[3] (1: serial's top bit, placed above commit_width so that widening serial to 4 bits moved no other field; SA's SYU batch, TI-862), commit_width (1: a chwidth.multi sibling that commits its register's width at retire without serial's hold, which sits on the last sibling only; AR-24 (c), OA's rev 222), ret (1: the branch is a ret, so OOE takes its target from ccv_rcu_ooe_done.aux and sets the redirect's stay; AR-24 (b), OA's rev 223), pair_second and pair_first (1 each: a pair's two decode slots under one ROB entry; TI-39, OA's rev 189. A uop that needs k rows of any RS class, or k names, occupies k slots, at most one row per class and one name a slot: the CAS pair, and every single-slot RMW atomic, which DEC emits as a pair (OI-80 (d), DA tab rev 94)), bypass_group (3: the codes of CCV_P_BYP_GROUPS; 0, don't-care, for an op that writes no result and reads no GPR, such as a branch or exit; OI-16, added 2026-10-08), rs_miu (1: the MIU reservation station), exec_rcu (1: RCU executes it, not a lane), cross_lane (1), writes_gpr (1), writes_pred (1), mem_kind (2: load, store, atomic, fence; meaningful with rs_miu), branch (1), serial[2:0] (3: with serial[3] the 4-bit serial code: 0 none, 1 chwidth, 2 barrier wait, 3 exit, 4 barrier arrive, 5 no-op: complete at rename (C_RECONV; RA-16 (f), OA's rev 393), 6 timed wait, 7 monitored wait (OI-386, TI-815), 8 monitor arm, 9 barrier init (SA's SYU batch, TI-862; no row carries 8 or 9 until OOE decodes them), 10-15 spare; TI-41, OA's rev 198; exit, TI-1: OOE holds it until every older uop of its warp completes and retires it as the warp's last), lat_class (3: 0 RCU, 1 lane, 2 L1-contracted load, 3 on completion, 4 SFU at CCV_LAT_SFU, 5 warp-collective at CCV_LAT_COLLECTIVE, 6-7 spare). mem_kind is don't-care unless rs_miu is set. SFU takes lat_class 4 and the warp-collective ops 5, with CCV_LAT_SFU and CCV_LAT_COLLECTIVE (Daniel's responses OA-4); a further fixed-latency unit takes 6 or 7, with its own latency parameter. Field set the OOE session's, bit order and codes the schema owner's; confirmed 2026-10-03.  Derived: = 16 + clog2(CCV_P_LAT_CLASSES) + clog2(CCV_P_BYP_GROUPS).
  // PRELIMINARY -- churn: MED
  localparam int CCV_P_W_SCHED_ATTR = 22;

  // Eight uop classes: integer, float, SFU and convert, memory, control, collective, predicate, spare. DEC decides whether class is derivable from opcode at all.
  // PRELIMINARY -- churn: LOW
  localparam int CCV_L_W_CLASS = 3;

  // One encoding across all three hops, owned by the schema (Q-34): a block may narrow it locally only as a strict projection, never a re-encoding. Narrowing at RCU->LANE is likely, but the ISA opcode census sets it. Anything decoding this field will be rewritten.
  // PRELIMINARY -- churn: HIGH  (the FIELD may change shape, not just this number)
  localparam int CCV_L_W_OPCODE = 9;

  // The copy-only op's opcode on ccv_ooe_rcu_issue and ccv_rcu_lane_ops: the all-ones code, which no ISA opcode takes. A masked load issues it beside the load, with the load's rob_tag and destinations and the old destination as merge_data: a lane returns merge_data on its inactive lanes, RCU writes only those, and no done comes back -- the load keeps one completion, its own (A-38). OOE clears the load's copy-pending at issue + CCV_LAT_LANE, as for any lane op; RCU owes the PRF write within CCV_LAT_LANE of accepting it.  Derived: = 2 ** CCV_L_W_OPCODE - 1.
  // PRELIMINARY -- churn: LOW
  localparam int CCV_OP_PRF_COPY = 511;

  // Memory operation, enumerated (AR's and OA's responses IS-11 and AR-21): 0 load, 1 store, 2 atomic-read (an atomic's A1: read the old values and hold the lines), 3 atomic-write (its A3: write the new values and release), 4 predicate load (ld.pred), 5 predicate store (st.pred), 0xE fence, 0xF OOE's bulk discard; 6-0xD spare. 4 and 5 are DEC's, one uop per predicate of the mask (AR's response TI-36): to OOE a load and a store; to MIU one word at lane 0's address. DEC emits load, store, the predicate transfers and fence from its table; 2, 3 and 0xF are OOE's alone (V-72, V-52). An atomic's operation is not here: it travels as the A2 lane op's opcode. The ISA has no prefetch, so there is no prefetch code (OA's response IS-11, which removes A-68's prefetch row). ordering is non-zero only with 0xE. Decoded by DEC and passed through OOE (A-68). Code 0xF is reserved for OOE's bulk discard (A-41): DEC never emits it.
  // PRELIMINARY -- churn: MED
  localparam int CCV_L_W_MEM_OP = 4;

  // Scratchpad bank access: read, write, and room for a read-modify variant.
  // PRELIMINARY -- churn: LOW
  localparam int CCV_L_W_SPM_OP = 2;

  // Coherent line request: acquire, release, probe response, writeback, grant acknowledgement. Follows the TL-C subset chosen.
  // PRELIMINARY -- churn: MED
  localparam int CCV_L_W_COH_OP = 4;

  // Kind of inbound message on ccv_exb_mlc_rsp: 0 = a response to a request; otherwise a probe and what it asks (to-invalid, to-branch, to-trunk, after TL-C Probe param). Replaces the one-bit inbound_probe flag.
  // PRELIMINARY -- churn: MED
  localparam int CCV_L_W_PROBE_TYPE = 2;

  // A grid's host tag (WA-1, WA-7 (3)): set by the host in the descriptor, carried on ccv_cru_rau_grid's first beat and on ccv_rau_cru_grid_evt, and matched by the kill request's kill_grid (ccv_cru_rau_cfg) against RAU's CCV_P_GRID_ENTRIES entries; a tag that matches none kills nothing, and all ones selects every grid. A tag, not an index: once it sized 256 grid slots.
  // PRELIMINARY -- churn: MED
  localparam int CCV_L_W_GRID_SEL = 8;

  // TL-C permission levels plus an explicit dirty bit, kept wider than TL-C needs so a CHI bridge maps without a second translation.
  // PRELIMINARY -- churn: MED
  localparam int CCV_L_W_OWNERSHIP = 3;

  // ITLB entry: physical page number, permissions, ASID and valid, rounded up.
  // PRELIMINARY -- churn: LOW
  localparam int CCV_L_W_ITLB_ENTRY = 64;

  // Operands shipped to a lane per beat. Whether a lane receives one instruction's operands or several, and whether the destination is read back for accumulate, both change this.
  // PRELIMINARY -- churn: HIGH  (the FIELD may change shape, not just this number)
  localparam int CCV_L_OPERANDS_PER_LANE = 3;

  // TL-C source id width on A, B, C and D: MLC's req_id to EXB, which EXB maps to the link without translation (AR 422; was 6, the tilelink_tlc sizing's). CCV_L_W_TL_OUT and CCV_L_W_TL_IN are derived from it.  Derived: = CCV_P_W_REQ_MLC_EXB.
  // PRELIMINARY -- churn: HIGH  (the FIELD may change shape, not just this number)
  localparam int CCV_L_W_TL_SOURCE = 8;

  // TL-C outbound, A + C + E plus a valid bit per TL channel, at 512-bit beat, 48-bit address, CCV_L_W_TL_SOURCE-bit source (8), 4-bit sink: A 635 + source (opcode 3, param 3, size 4, source, address 48, mask 64, data 512, corrupt 1), C 571 + source (A without mask), E 4 (sink), valids 3.  Derived: = (635 + CCV_L_W_TL_SOURCE) + (571 + CCV_L_W_TL_SOURCE) + 4 + 3.
  // PRELIMINARY -- churn: HIGH  (the FIELD may change shape, not just this number)
  localparam int CCV_L_W_TL_OUT = 1229;

  // TL-C inbound, B + D plus a valid bit per TL channel: B 635 + source (as A), D 527 + source (opcode 3, param 2, size 4, source CCV_L_W_TL_SOURCE, sink 4, denied 1, data 512, corrupt 1), valids 2. The earlier single 1760 reproduces exactly as A + C + D + E + 5 valids -- it never included B, the probe.  Derived: = (635 + CCV_L_W_TL_SOURCE) + (527 + CCV_L_W_TL_SOURCE) + 2.
  // PRELIMINARY -- churn: HIGH  (the FIELD may change shape, not just this number)
  localparam int CCV_L_W_TL_IN = 1180;

  // CSR address, the host's: [15:8] the instance, [7:2] the word, [1:0] zero (params/csr_map.json; Q-59, AR 519-521, TI-801). Only CRU's host port carries it; CRU decodes [15:8] and a slot sees the word alone, CCV_L_W_CSR_WORD (TI-801 (2)).
  // PRELIMINARY -- churn: MED
  localparam int CCV_L_W_CSR_ADDR = 16;

  // CSR address as a slot sees it: the word in its instance's 256-byte window, the host address's [7:2] (params/csr_map.json). csr_req carries it on every block; CRU's own host-side csr_req carries CCV_L_W_CSR_ADDR (the schema's fabric host_width).  Requires: CCV_L_W_CSR_WORD + 10 == CCV_L_W_CSR_ADDR.
  // PRELIMINARY -- churn: LOW
  localparam int CCV_L_W_CSR_WORD = 6;

endpackage

/* verilator lint_on UNUSEDPARAM */
`endif // CCV_PARAMS_PKG_SV
