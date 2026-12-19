//===-- ooe_decq_tb.sv - ooe_decq and its payload slices, as ccv_ooe wires them =//
//
// The bench top for test/ooe/decq_tb.cpp: ooe_decq and its two payload
// slices (ooe_decq_pay, OA 670), behind ooe_decq's ports as they were
// before the cut, so the bench drives and reads them unchanged. The low
// slice (u_dqpl) holds the payload's low P - PF bits, which the heads
// carry, their low PA the admission bits; the fill's slice (u_dqpf) holds
// the top PF, the fill's, its low PK carried by the heads too. Head (s, i)
// is {the fill slice's PK, the low slice's P - PF}. The clock-gating
// units' scopes are u_decq, u_dqpl and u_dqpf. It needs PF > 0, PK > 0 and
// PA <= P - PF.
//===----------------------------------------------------------------------===//
module ooe_decq_tb #(
  parameter int S = 4,
  parameter int Q = 12,
  parameter int D = 12,
  parameter int E = 6,
  parameter int R = 4,
  parameter int P = 16,
  parameter int PA = 6,
  parameter int PX = 0,
  localparam int PXW = PX > 0 ? PX : 1,
  parameter int PF = 8,
  parameter int PK = 2,
  parameter bit FL = 1,
  parameter int FXB = -1,          // the fill slice's final_exit bit (OI-437); -1 none
  parameter int SRB = 0,           // the payload's serial, its lsb (FXB >= 0)
  localparam int LS = $clog2(S),
  localparam int LD = $clog2(D),
  localparam int LC = $clog2(D + 1),
  localparam int LU = $clog2(Q + 1),
  localparam int H  = 2 * R - 1,
  localparam int NA = H - R,
  localparam int PL = P - PF,      // the low slice's bits
  localparam int PH = PL + PK,
  localparam int SGF = E * (1 + S + E + E)
) (
  input  logic             ooe_core_clk,
  input  logic             ooe_rst_r00h,
  input  logic             enq_l_cq00h,
  input  logic [E-1:0]     enq_v_cq01h,
  input  logic [E*LS-1:0]  enq_slot_cq01h,
  input  logic [E*P-1:0]   enq_pay_cq01h,
  input  logic [E*PXW-1:0] enq_px_cq01h,
  input  logic [S*(R+1)-1:0] deq_k_cq01h,
  input  logic [S-1:0]     deq_sel_cq01h,
  input  logic [S-1:0]     flush_cq01h,
  output logic [S*LC-1:0]  cnt_cq02h,
  output logic [S-1:0]     hw_cq02h,
  output logic [S*H-1:0]   head_v_cq02h,
  output logic [S*R*PH-1:0] head_pay_cq02h,
  output logic [S*NA*PA-1:0] head_adm_cq02h,
  output logic [LU-1:0]    used_cq02h,
  output logic [S*LC-1:0]  crd_cq02h,
  output logic [S-1:0]     arr_cq02h,
  output logic [S*R*PF-1:0] fill_cq02h
);
  logic [2*(Q*LD+Q)-1:0] xhpb;
  logic [2*Q*LS-1:0]     xown;
  logic [2*Q*E-1:0]      xrq;
  logic [2*E-1:0]        xgkv;
  logic [2*SGF-1:0]      xsgf;
  logic [2*S*(D+1)-1:0]  xcoh;
  logic [2*S*(R+1)-1:0]  xtko;
  logic [Q*LS-1:0]       fo_nx;
  logic [Q*LD+Q-1:0]     fpb_nx;
  ooe_decq #(.S(S), .Q(Q), .D(D), .E(E), .R(R), .PX(PX), .FL(FL), .NX(2)) u_decq (
    .ooe_core_clk, .ooe_rst_r00h, .enq_l_cq00h, .enq_v_cq01h, .enq_slot_cq01h, .enq_px_cq01h,
    .deq_k_cq01h, .deq_sel_cq01h, .flush_cq01h, .cnt_cq02h, .hw_cq02h, .head_v_cq02h, .used_cq02h,
    .crd_cq02h, .arr_cq02h,
    .xhpb_cq02h(xhpb), .xown_cq02h(xown), .xrq_cq02h(xrq), .xgkv_cq02h(xgkv), .xsgf_cq02h(xsgf),
    .xcoh_cq02h(xcoh), .xtko_cq02h(xtko), .fo_nx_cq02h(fo_nx), .fpb_nx_cq02h(fpb_nx));
  logic [E*PL-1:0] pay_l;
  logic [E*PF-1:0] pay_f;
  logic [E*3-1:0]  ser;
  always_comb
    for (int k = 0; k < E; k++) begin
      pay_l[k * PL +: PL] = enq_pay_cq01h[k * P +: PL];
      pay_f[k * PF +: PF] = enq_pay_cq01h[k * P + PL +: PF];
      ser[k * 3 +: 3]     = enq_pay_cq01h[k * P + SRB +: 3];
    end
  logic [S*R*PL-1:0] hp_l;
  logic [S*R*PK-1:0] hp_f;
  logic [S*NA*1-1:0] ha_f_nc;
  logic [S*R*1-1:0]  fill_l_nc;
  ooe_decq_pay #(.S(S), .Q(Q), .D(D), .E(E), .R(R), .B(PL), .HB(PL), .AB(PA), .FF(0)) u_dqpl (
    .ooe_core_clk, .ooe_rst_r00h, .enq_l_cq00h, .enq_v_cq01h, .enq_slot_cq01h, .enq_pay_cq01h(pay_l), .enq_ser_cq01h('0),
    .deq_k_cq01h, .deq_sel_cq01h, .flush_cq01h,
    .hpb_cq02h(xhpb[0 +: Q * LD + Q]), .own_cq02h(xown[0 +: Q * LS]), .rq_cq02h(xrq[0 +: Q * E]),
    .gkv_cq02h(xgkv[0 +: E]), .sgf_cq02h(xsgf[0 +: SGF]), .coh_cq02h(xcoh[0 +: S * (D + 1)]),
    .tko_cq02h(xtko[0 +: S * (R + 1)]), .fo_nx_cq02h('0), .fpb_nx_cq02h('0),
    .head_pay_cq02h(hp_l), .head_adm_cq02h(head_adm_cq02h), .fill_cq02h(fill_l_nc));
  ooe_decq_pay #(.S(S), .Q(Q), .D(D), .E(E), .R(R), .B(PF), .HB(PK), .AB(0), .FF(1), .FXB(FXB)) u_dqpf (
    .ooe_core_clk, .ooe_rst_r00h, .enq_l_cq00h, .enq_v_cq01h, .enq_slot_cq01h, .enq_pay_cq01h(pay_f), .enq_ser_cq01h(ser),
    .deq_k_cq01h, .deq_sel_cq01h, .flush_cq01h,
    .hpb_cq02h(xhpb[Q * LD + Q +: Q * LD + Q]), .own_cq02h(xown[Q * LS +: Q * LS]), .rq_cq02h(xrq[Q * E +: Q * E]),
    .gkv_cq02h(xgkv[E +: E]), .sgf_cq02h(xsgf[SGF +: SGF]), .coh_cq02h(xcoh[S * (D + 1) +: S * (D + 1)]),
    .tko_cq02h(xtko[S * (R + 1) +: S * (R + 1)]), .fo_nx_cq02h(fo_nx), .fpb_nx_cq02h(fpb_nx),
    .head_pay_cq02h(hp_f), .head_adm_cq02h(ha_f_nc), .fill_cq02h(fill_cq02h));
  always_comb
    for (int k = 0; k < S * R; k++) head_pay_cq02h[k * PH +: PH] = {hp_f[k * PK +: PK], hp_l[k * PL +: PL]};
endmodule
