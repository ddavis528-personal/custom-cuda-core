//===-- dec_fn.svh - DEC's X formation and E's siblings ---------------------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-66):
//       (3) X is ccv_op_dec, the generated hit plane; (4) what the queue
//       holds; D11 (9) the fault uop; D12 (13), (20), (21).
// Model: sim/dec/dec_decode.cpp, decodeWord() (sources()), buildUops();
//       sim/dec/dec_block.cpp, decode() and faultUops().
//
// Included inside each DEC module that needs them (dec_slot, dec_emit, the
// bench top), after `import ccv_ops_pkg::*;`, as ccv_secded.svh is: the
// gate's Yosys takes no package that reads compilation-unit types.
//   dec_x(d, sl, f, opf)       X: the decoded word (ccv_op_dec), FET's
//                              predecode count (ccv_op_slots) and FET's
//                              message to the entry, as decode() and
//                              buildUops() make an instruction's uops.
//   dec_uop_of(e, k)           E: the entry's k-th uop (D13 (4): the
//                              register or predicate a MASK_POP sibling
//                              names, a pair's first or second bit and
//                              commit_width; the fault copies).
// dec_slot calls dec_x; dec_emit calls dec_uop_of (D13 item 11, step 3);
// test/dec/dec_slot_tbtop.sv calls it for the bench.
//
// STAND-IN (D13 item 11 (1); EI-20): four per-row facts buildUops reads
// by opcode name are in neither ccv_op_attr_t nor ccv_op_info_t yet.
// dec_standin_opfacts gives them by opcode until TI's generated info
// carries them; it then goes, and dec_slot holds no per-row table.
//
// Run modes the RTL does not follow (EI-20): CCV_DEC_POR_COPY_AS_PMOV
// (off) and CCV_BAR_RELEASE (on, as ccv_op_attr_t's sched_attr is made).
//===----------------------------------------------------------------------===//
// Each function reads the fields its rule needs; the rest of its arguments
// go unused.
/* verilator lint_off UNUSEDSIGNAL */

function automatic dec_opfacts_t dec_standin_opfacts(input logic [W_OPCODE-1:0] opc);
  dec_opfacts_t f;
  f = '0;
  case (opc)
    9'd12, 9'd13: f.xfer = 2'd1;                    // SZ_GLOBAL_LD_U8, _S8
    9'd14, 9'd15: f.xfer = 2'd2;                    // SZ_GLOBAL_LD_U16, _S16
    9'd16:        f.xfer = 2'd1;                    // SZ_GLOBAL_ST_8
    9'd17:        f.xfer = 2'd2;                    // SZ_GLOBAL_ST_16
    9'd125, 9'd126: f.cas = 1'b1;                   // CAS_G, CAS_S
    9'd146:       f.pmov = 1'b1;                    // PMOV
    default: ;
  endcase
  f.xfer_signed = opc == 9'd13 || opc == 9'd15;
  dec_standin_opfacts = f;
endfunction

// OpInfo's int8 index as ccv_op_info_t holds it: 4-bit two's complement.
function automatic logic [32:0] dec_imm_at(input ccv_op_dec_t d, input logic [3:0] k);
  logic [32:0] v;
  v = '0;
  if (!k[3]) begin
    if (k == 4'd0) v = d.imm[0];
    else if (k == 4'd1) v = d.imm[1];
    else if (k == 4'd2) v = d.imm[2];
  end
  dec_imm_at = v;
endfunction

// The lowest set bit's index (0 when none).
function automatic logic [3:0] dec_low_bit(input logic [15:0] m);
  logic [3:0] b;
  b = '0;
  for (int i = 15; i >= 0; i--) if (m[i]) b = 4'(i);
  dec_low_bit = b;
endfunction

// The k-th set bit's index, ascending (0 when there is none).
function automatic logic [3:0] dec_nth_bit(input logic [15:0] m, input logic [3:0] k);
  logic [3:0] b;
  logic [4:0] seen;
  b = '0;
  seen = '0;
  for (int i = 0; i < 16; i++) begin
    if (m[i] && seen == {1'b0, k}) b = 4'(i);
    seen = seen + 5'(m[i]);
  end
  dec_nth_bit = b;
endfunction

// A mask's popcount, 1 when empty (popOr1).
function automatic logic [DEC_W_N-1:0] dec_pop_or1(input logic [15:0] m);
  logic [DEC_W_N-1:0] c;
  c = '0;
  for (int i = 0; i < 16; i++) c = c + DEC_W_N'(m[i]);
  dec_pop_or1 = (c == '0) ? DEC_W_N'(1) : c;
endfunction

// X: the instruction's entry. d is ccv_op_dec(f.instr), sl ccv_op_slots
// of it. decode()'s order: a fetch fault, then F-ILLEGAL (no row, then
// length, then range: D13 (3); the cause is one), then buildUops.
function automatic dec_entry_t dec_x(input ccv_op_dec_t d, input ccv_op_slots_t sl,
                                    input ccv_fet_dec_instr_t f, input dec_opfacts_t opf);
  dec_entry_t e;
  ccv_op_attr_t a;
  ccv_op_info_t inf;
  logic legal;
  logic [15:0] g;   // four 4-bit registers, i at [4*i +: 4] (CCV-L26)
  logic [2:0] gn;
  logic [15:0] gs;
  logic [15:0] chwm;
  logic [3:0] pg;
  logic pn;
  logic [32:0] imm;
  logic [5:0] q01;
  e = '0;
  a = d.attr;
  inf = d.info;
  // The fault uop's fields (faultUops): every other field zero.
  e.u.warp_id     = f.warp_id;
  e.u.fetch_epoch = f.fetch_epoch;
  e.u.pc          = f.pc;
  e.u.group_mask  = f.group_mask;
  e.u.ilen        = f.length;
  legal = d.legal && ({1'b0, d.bytes} == {1'b0, f.length, 1'b0} + 4'd2);
  if (f.fetch_fault) begin
    e.kind = DEC_DK_FAULT;
    e.n = DEC_W_N'(1);
    e.u.cause = DEC_CAUSE_FETCH;
    e.u.imm = 32'(f.instr[15:0]);
  end else if (!legal) begin
    e.kind = DEC_DK_FAULT;
    e.n = sl.slots;                     // 1 when no predecode entry matches
    e.u.cause = DEC_CAUSE_ILLEGAL;
  end else begin
    // sources(): the GPRs read, by srcRegs' rules.
    for (int i = 0; i < 4; i++) begin
      g[4*i +: 4] = d.gin[i];
      gs[4*i +: 4] = '0;
    end
    gn = d.gin_n;
    chwm = d.imm[0][15:0];              // chwMask: 0 past imm_n
    if (a.chw == 2'd1) begin
      gs[4*0 +: 4] = d.gin[0];
    end else if (a.chw == 2'd2) begin
      gs[4*0 +: 4] = dec_low_bit(chwm);
    end else if (a.ret) begin
      gs[4*0 +: 4] = (d.imm_n != '0) ? d.imm[0][7:4] : 4'd14;
    end else begin
      if (inf.old_dst_use && d.gdst_v && gn > a.nsrc && d.gin[0] == d.gdst) begin
        g[4*0 +: 4] = d.gin[1];
        g[4*1 +: 4] = d.gin[2];
        g[4*2 +: 4] = d.gin[3];
        g[4*3 +: 4] = '0;
        gn = gn - 3'd1;
      end
      if (a.cls != CLS_ATOMIC && gn > a.nsrc) gn = a.nsrc;
      for (int i = 0; i < 4; i++) gs[4*i +: 4] = (3'(i) < gn) ? g[4*i +: 4] : 4'd0;
    end
    // The guard and the predicate destination (Q-21).
    pg = '0;
    pn = 1'b0;
    if ((a.guard || a.pdata) && d.qual_n != '0) begin
      pg = {2'b0, d.qual[0][1:0]};
      pn = d.qual[0][2];
    end
    e.u.final_exit  = f.final_exit;
    e.u.all_waiting = f.all_waiting;
    e.u.uop_class   = $bits(e.u.uop_class)'(a.cls);
    e.u.sched_attr  = a.sched_attr;
    e.u.src_valid   = 3'((4'd1 << a.nsrc) - 4'd1);
    e.u.pred_use    = a.guard ? 2'd1 : a.pdata ? 2'd2 : 2'd0;
    e.u.imm_kind    = a.imm_kind;
    if (a.cls == CLS_LOAD || a.cls == CLS_STORE || a.cls == CLS_ATOMIC) begin
      e.u.mem_op = a.pxfer ? (a.cls == CLS_STORE ? DEC_MEM_PSTORE : DEC_MEM_PLOAD)
                           : (a.cls == CLS_STORE ? DEC_MEM_STORE : DEC_MEM_LOAD);
      e.u.space  = a.shared;
    end else if (a.cls == CLS_FENCE) begin
      e.u.mem_op   = DEC_MEM_FENCE;
      e.u.ordering = d.imm[0][4:0];
    end else if (inf.release_fence) begin
      e.u.mem_op   = DEC_MEM_FENCE;
      e.u.ordering = DEC_ORD_ARRIVE;
    end
    e.u.opcode    = d.opcode;
    e.u.src_arch  = {gs[4*0 +: 4], gs[4*1 +: 4]};
    e.u.src2_arch = gs[4*2 +: 4];
    e.u.dst_arch  = (a.chw != 2'd0) ? gs[4*0 +: 4] : d.gdst_v ? d.gdst : 4'd0;
    // imm (buildUops' chain).
    imm = !inf.disp_imm[3] ? dec_imm_at(d, inf.disp_imm) : dec_imm_at(d, inf.alu_imm);
    q01 = {d.qual[1][2:0], d.qual[0][2:0]};
    if (a.cls == CLS_BRANCH) imm = d.imm[0];
    else if (a.cross_lane && a.nsrc == '0) begin
      if (d.qual_n >= 2'd2) imm = 33'({d.qual[1][2:0], d.qual[1][2:0]});
    end else if (a.cls == CLS_PRED_LOGIC) begin
      if (d.qual_n >= 2'd2) imm = opf.pmov ? 33'({d.qual[0][2:0], d.qual[0][2:0]}) : 33'(q01);
    end else if (a.cls == CLS_BAR_ARRIVE || a.cls == CLS_BAR_WAIT) imm = d.imm[0];
    else if (a.chw != 2'd0) imm = 33'(dec_imm_at(d, (a.chw == 2'd2) ? 4'd1 : 4'd0) & 33'd3);
    else if (!inf.srd_sel[3] && inf.srd_sel >= 4'd4) imm = '0;
    e.u.imm      = imm[31:0];
    e.u.pred_neg = pn;
    e.u.scale_en = dec_imm_at(d, inf.scale_imm) != '0;
    if (!inf.slot_imm[3]) begin
      e.u.slot_form = 1'b1;
      e.u.arg_slot  = dec_imm_at(d, inf.slot_imm)[3:0];
    end
    e.u.local_form    = inf.local_frame;
    e.u.xfer_size     = opf.xfer;
    e.u.xfer_signed   = opf.xfer_signed;
    e.u.pred_guard    = pg[1:0];
    e.u.pred_dst      = d.pdst_v ? d.pdst : 2'd0;
    e.u.pred_we       = a.pwrite && !a.pxfer;
    e.u.checkpoint_id = f.checkpoint_id;
    e.u.pred_taken    = f.pred_taken;
    // The crack (buildUops' order: chwidth.multi, then the pair, then a
    // predicate transfer).
    e.n = DEC_W_N'(1);
    e.kind = DEC_DK_ONE;
    if (a.chw == 2'd2) begin
      e.kind = DEC_DK_CHWM;
      e.mask = chwm;
      e.n = dec_pop_or1(chwm);
    end else if (a.cls == CLS_ATOMIC) begin
      e.kind = opf.cas ? DEC_DK_CAS : DEC_DK_ATOM;
      e.n = DEC_W_N'(2);
      e.gs3 = gs[4*3 +: 4];
    end else if (a.pxfer) begin
      e.kind = DEC_DK_PX;
      e.mask = {12'b0, d.qual[0][3:0]};
      e.n = dec_pop_or1(e.mask);
    end
  end
  dec_x = e;
endfunction

// E: the entry's k-th uop (k < e.n).
function automatic ccv_dec_ooe_uop_t dec_uop_of(input dec_entry_t e, input logic [3:0] k);
  ccv_dec_ooe_uop_t v;
  logic [$bits(v.sched_attr)-1:0] sa;
  logic [3:0] r;
  v = e.u;
  sa = e.u.sched_attr;
  r = dec_nth_bit(e.mask, k);
  case (e.kind)
    DEC_DK_CHWM: begin
      // A chwidth per register, ascending; the hold on the last only.
      v.src_arch = {r, 4'd0};
      v.dst_arch = r;
      if (e.mask == '0) begin
        // D12 (13): one sibling naming no register.
        v.src_valid = '0;
        v.sched_attr[DEC_SA_GDST] = 1'b0;
      end
      if ({1'b0, k} + DEC_W_N'(1) != e.n) begin
        v.sched_attr = sa;
        v.sched_attr[5:3] = 3'd0;               // kSerNone
        v.sched_attr[DEC_SA_CW] = 1'b1;
      end
    end
    DEC_DK_ATOM, DEC_DK_CAS: begin
      // The address first; rs and rd second (TI-39).
      if (k == 4'd0) begin
        v.src2_arch = '0;
        v.src_valid = 3'd3;
        v.dst_arch = '0;
        v.sched_attr[DEC_SA_GDST] = 1'b0;
        v.sched_attr[DEC_SA_PAIR1] = 1'b1;
        if (e.kind == DEC_DK_CAS) begin
          v.sched_attr = sa;
          v.sched_attr[DEC_SA_GDST:DEC_SA_PSRC] = 2'b00;
          v.sched_attr[DEC_SA_PAIR1] = 1'b1;
          v.pred_we = 1'b0;
          v.pred_dst = '0;
        end
      end else begin
        v.src_arch = {e.u.src2_arch, (e.kind == DEC_DK_CAS) ? e.gs3 : 4'd0};
        v.src2_arch = '0;
        v.src_valid = (e.kind == DEC_DK_CAS) ? 3'd3 : 3'd1;
        v.sched_attr[DEC_SA_PAIR2] = 1'b1;
      end
    end
    DEC_DK_PX: begin
      // A uop per predicate of the mask, ascending, at disp + 4p (TI-36).
      v.imm = e.u.imm + 32'({r, 2'b00});
      if (e.mask == '0) begin
        v.pred_we = 1'b0;
        v.pred_use = '0;
        v.sched_attr[DEC_SA_PSRC] = 1'b0;
      end else if (e.u.uop_class == $bits(e.u.uop_class)'(CLS_LOAD)) begin
        v.pred_dst = r[1:0];
        v.pred_we = 1'b1;
      end else begin
        v.pred_guard = r[1:0];
        v.pred_neg = 1'b0;
      end
    end
    default: ;   // DEC_DK_ONE, DEC_DK_FAULT: the entry's uop, as many times as n
  endcase
  dec_uop_of = v;
endfunction

/* verilator lint_on UNUSEDSIGNAL */
