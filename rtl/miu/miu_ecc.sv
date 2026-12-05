//===-- miu_ecc.sv - MIU R2: one rsp slot's line, its non-zero syndrome flag ===//
//
// Spec: CCV per-block architecture specs, MIU tab (rev 313), the module
//       partition's miu_ecc row (4, one per rsp slot, R2, 0 flops: the
//       (137,128) syndrome over the slot's line, 8 code words (MA-29), the
//       non-zero flag only); MA rev 441 (re:MI-151 (1), (2)).
//
// Combinational, an inner helper of miu_out, timed in it
// (miu_ecc.ngd.json; NGD-5 allows no input-to-output path through a
// module of its own). It reads miu_rcap's capture of one ccv_dcu_miu_rsp
// slot, read_data (1,024 bits, 8 code words of 128) and check_bits (8 x 9),
// and flags a non-zero syndrome per word (flag[w]; miu_out ORs them, with
// the slots a memop reads, in one AND-OR, a level shallower than an OR
// here first): a CE or a UE alike, since
// either withholds the memop's completion and DCU answers the req_id again
// (MA rev 441 (2): a CE's corrected line, a recovered UE's refetch). No
// syndrome leaves it: MIU corrects nothing.
//===----------------------------------------------------------------------===//
module miu_ecc #(
  parameter  int WD = ccv_params_pkg::CCV_W_DATA,              // a line, 1024
  parameter  int CW = ccv_params_pkg::CCV_DCU_ECC_CHECK_W,     // its check bits, 72
  localparam int K  = 128,                                     // a code word's data
  localparam int NW = WD / K,                                  // code words, 8
  localparam int R  = CW / NW                                  // a word's check bits, 9
) (
  input  logic [WD-1:0] rd,
  input  logic [CW-1:0] cb,
  output logic [NW-1:0] flag
);
  logic [NW*R-1:0] syn;
  for (genvar w = 0; w < NW; w++) begin : g_w
    ccv_common_secded_syn #(.K(K)) u_syn (
      .data(rd[w*K +: K]),
      .chk (cb[w*R +: R]),
      .syn (syn[w*R +: R])
    );
  end
  for (genvar w = 0; w < NW; w++) begin : g_f
    assign flag[w] = |syn[w*R +: R];
  end
endmodule
