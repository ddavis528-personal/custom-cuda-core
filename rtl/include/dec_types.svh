//===-- dec_types.svh - DEC's queue entry and its codes --------------------===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (FA, revs 62-66):
//       (4) what the queue holds; D11 (9) the fault uop.
// Model: sim/dec/dec_decode.cpp buildUops(); sim/dec/dec_block.cpp decode().
//
// One instruction's queue entry, dec_entry_t: the uop every sibling shares
// (u) and what E needs to form the rest: the crack kind, the count, the
// mask the siblings name and a CAS's fourth source. Its functions are in
// dec_fn.svh, which each DEC module includes in its own scope.
//
// Compilation-unit items, as ccv_interfaces.svh's are (ooe_pl.svh's note):
// the gate's Yosys takes no package that reads them. Every name carries
// DEC_ or dec_, since the whole core is one compilation unit.
//===----------------------------------------------------------------------===//
`ifndef DEC_TYPES_SVH
`define DEC_TYPES_SVH
`include "ccv_interfaces.svh"


/* verilator lint_off UNUSEDPARAM */
// The crack kind (D13 (4)).
localparam logic [2:0] DEC_DK_ONE   = 3'd0;   // one uop
localparam logic [2:0] DEC_DK_FAULT = 3'd1;   // n identical fault uops (D11 (9), D12 (20))
localparam logic [2:0] DEC_DK_CHWM  = 3'd2;   // chwidth.multi: a uop per register of the mask
localparam logic [2:0] DEC_DK_ATOM  = 3'd3;   // an atomic pair (Format M)
localparam logic [2:0] DEC_DK_CAS   = 3'd4;   // a compare-and-swap pair
localparam logic [2:0] DEC_DK_PX    = 3'd5;   // a predicate transfer: a uop per predicate

localparam int DEC_W_N = 5;                   // uops, 1 to 16

// ccv_dec_ooe_uop's codes, as stub.h names them.
localparam logic [3:0] DEC_MEM_LOAD = 4'd0, DEC_MEM_STORE = 4'd1, DEC_MEM_PLOAD = 4'd4,
                       DEC_MEM_PSTORE = 4'd5, DEC_MEM_FENCE = 4'he;
localparam logic [4:0] DEC_ORD_ARRIVE = 5'd16;          // kArriveOrdering
localparam logic [3:0] DEC_CAUSE_FETCH = 4'd1, DEC_CAUSE_ILLEGAL = 4'd2;
localparam int DEC_SA_PSRC = 9, DEC_SA_GDST = 10, DEC_SA_PAIR1 = 17, DEC_SA_PAIR2 = 18,
               DEC_SA_CW = 20;                        // sched_attr's bits (stub.h)
/* verilator lint_on UNUSEDPARAM */

typedef struct packed {
  ccv_dec_ooe_uop_t u;     // the uop every sibling shares
  logic [2:0] kind;        // DEC_DK_*
  logic [DEC_W_N-1:0] n;       // uops
  logic [15:0] mask;       // CHWM: the register mask; PX: the predicate mask, [3:0]
  logic [3:0] gs3;         // CAS: rs_swap, the second's src_arch[3:0]
} dec_entry_t;

// STAND-IN for EI-20 (xferOf, xferSigned, isCas, PMOV), by opcode
// (params/ops.json's position + 1). Removed when ccv_op_info_t has them.
typedef struct packed {
  logic [1:0] xfer;
  logic xfer_signed;
  logic cas;
  logic pmov;
} dec_opfacts_t;

`endif // DEC_TYPES_SVH
