//===-- dec_tbtop.sv - DEC's datapath bench top: four dec_slots, dec_emit ---===//
//
// Wraps rtl/dec/dec_slot.sv (one per tier-1 slot) and rtl/dec/dec_emit.sv,
// wired as ccv_dec will wire them (D13 (1): the parent only wires), for
// test/dec/dec_tb.cpp, which holds the ports to the DEC model, cycle by
// cycle. Not a unit; the units are its children.
//
// The selection copies' checker (D13 (6), (10)): every cycle each
// dec_slot's pop and cursor equal dec_emit's selection for that slot.
// Its negative control, ctl[0], perturbs slot 2's copy of the credit
// view (bit 0), which the checker must catch. ctl[1] hides the clear (kx)
// from dec_emit, which then sends a killed slot's picks and selects from
// it: the bench must catch it at the ports (the checker is off for it).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`include "dec_types.svh"
`include "ccv_ops_pkg.sv"
`include "dec_sel.svh"
module dec_tbtop
  import ccv_ops_pkg::*;
#(
  localparam int NT = DEC_NT,
  localparam int NO = DEC_NO,
  localparam int NH = DEC_NHS,
  localparam int WL = ccv_params_pkg::CCV_W_WARP_ID + ccv_prov_pkg::CCV_P_W_FETCH_EPOCH,
  localparam int WE = $bits(dec_entry_t),
  localparam int WU = $bits(ccv_dec_ooe_uop_t)
) (
  input  logic                             dec_core_clk,
  input  logic                             rst_n,
  input  logic                             kill_valid,
  input  logic [31:0]                      kill_warp_mask,
  input  logic [2*NT-1:0]                  fv,
  input  ccv_fet_dec_instr_t [2*NT-1:0]    fp,
  output logic [2*NT-1:0]                  fcr,
  output logic [NO-1:0]                    uop_valid,
  output logic [NO*WU-1:0]                 uop_payload,
  input  logic [NO-1:0]                    uop_credit,
  input  logic [1:0]                       ctl,
  // Observed: the credit view, the pointer, each slot's count.
  output logic [NO-1:0]                    cv,
  output logic [1:0]                       ptr,
  output logic [4*NT-1:0]                  hcnt,
  output logic [NT-1:0]                    ne
);
  logic [1:0] sl_ptr;
  logic [NO-1:0] sl_cred;
  logic [NT-1:0] sl_flag;
  logic [NT*NT-1:0] sl_older;
  logic [NT-1:0] kx;
  logic [NT*DEC_W_QS-1:0] qs;
  logic [NT*DEC_W_XN-1:0] xn;
  logic [NT*NH*WL-1:0] lead;
  logic [NT*NH*WE-1:0] head;
  for (genvar k = 0; k < NT; k++) begin : g_s
    logic [NO-1:0] cr;
    assign cr = (k == 2) ? (sl_cred ^ NO'(ctl[0])) : sl_cred;
    dec_slot #(.S(k)) u_slot (
      .dec_core_clk, .rst_n, .kill_valid, .kill_warp_mask,
      .fv(fv[2*k +: 2]), .fp0(fp[2*k]), .fp1(fp[2*k + 1]),
      .sl_ptr_cd02h(sl_ptr), .sl_cred_cd02h(cr), .sl_flag_cd02h(sl_flag),
      .sl_older_cd02h(sl_older), .sl_kx_cd02h(kx), .sl_qs_cd02h(qs), .sl_xn_cd02h(xn),
      .fcr(fcr[2*k +: 2]),
      .kx_cd02h(kx[k]), .qs_cd02h(qs[k*DEC_W_QS +: DEC_W_QS]), .xn_cd02h(xn[k*DEC_W_XN +: DEC_W_XN]),
      .lead_cd03h(lead[k*NH*WL +: NH*WL]), .head_cd04h(head[k*NH*WE +: NH*WE]),
      .hcnt_cd02h(hcnt[4*k +: 4]), .ne_cd02h(ne[k])
    );
  end
  dec_emit u_emit (
    .dec_core_clk, .rst_n,
    .kx_cd02h(kx & ~{NT{ctl[1]}}), .qs_cd02h(qs), .xn_cd02h(xn), .lead_cd03h(lead), .head_cd04h(head),
    .sl_ptr_cd02h(sl_ptr), .sl_cred_cd02h(sl_cred), .sl_flag_cd02h(sl_flag),
    .sl_older_cd02h(sl_older),
    .uop_valid, .uop_payload, .uop_credit, .uop_stall('0)
  );
  assign cv = sl_cred;
  assign ptr = sl_ptr;

  // The copies' checker (D13 (6), (10)).
  logic [NT-1:0] same;
  for (genvar k = 0; k < NT; k++) begin : g_cmp
    assign same[k] = g_s[k].u_slot.po_cd02h == u_emit.sel_cd02h.pop[k*3 +: 3] &&
                     g_s[k].u_slot.cs_cd02h == u_emit.sel_cd02h.cur[k*4 +: 4];
  end
  always @(posedge dec_core_clk) begin
    if (u_emit.rstd_cr02h_n && !ctl[1])   // killx is the ports' to catch
      assert (same == '1) else $error("dec_sel_copy: a dec_slot's pop or cursor differs from dec_emit's (%b)", same);
  end
endmodule
