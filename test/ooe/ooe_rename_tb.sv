//===-- ooe_rename_tb.sv - bench top: ooe_rename beside ooe_rat -------------===//
//
// Not a block: test/ooe/rename_tb.cpp's top. ooe_rename (the go, Rename 1
// and 2, the free lists) with ooe_rat wired as the core will have them: the take is
// ooe_rat's take lead, the Rename 1 register its pending write, its maps the
// heads' reads; the heads' branch fields go to ooe_rat as decq gives them.
// The rest (decq's heads, rename's registers the go reads, the ROB's
// retirements and whole-map events, the frees, ooe_rs's grant) comes from
// the bench.
//===----------------------------------------------------------------------===//
`include "ooe_pl.svh"
module ooe_rename_tb #(
  parameter int S  = 4,
  parameter int R  = 4,
  parameter int RP = 2,                  // retire ports per slot
  parameter int C  = 4,
  parameter int NG = 192,
  parameter int NP = 48,
  parameter int GW = 10,
  parameter int PW = 6,
  parameter logic [GW-1:0] GZERO = '1,
  parameter logic [PW-1:0] PZERO = '1,
  parameter int N  = 62,
  parameter int NR = 30,
  parameter int NU = 8,
  parameter int G  = 8,
  parameter logic [2*NU*G*G-1:0] CT = '1,
  parameter int AG = 16,
  parameter int AP = 4,
  parameter int FLG = 16,
  parameter int CLG = 64,
  parameter int FLP = 4,
  parameter int CLP = 20,
  parameter int NS = 0,                  // GPR row sections (rename_tb's sectioned build: 4)
  localparam int NSB = (NS > 0) ? NS : 1,
  localparam int PA = 9,
  localparam int H  = 2 * R - 1,
  localparam int NC = S * R,
  localparam int LS = (S > 1) ? $clog2(S) : 1,
  localparam int LC = (C > 1) ? $clog2(C) : 1,
  localparam int MW = 16 * GW + 4 * PW,
  localparam int FW = 130,
  localparam int LA = $clog2(R + 1),
  localparam int LR = (R > 1) ? $clog2(R) : 1,
  localparam int XW = 21,
  localparam int P  = 2 * R,
  localparam int W  = $clog2(N)
) (
  input  logic              ooe_core_clk,
  input  logic              ooe_rst_r00h,
  input  logic [S*H-1:0]    hv_cq01h,
  input  logic [S*H*PA-1:0] ha_cq01h,
  input  logic [NC*3*4-1:0] c_src_cq01h,
  input  logic [NC*4-1:0]   c_dst_cq01h,
  input  logic [NC*2-1:0]   c_pguard_cq01h,
  input  logic [NC*2-1:0]   c_pdst_cq01h,
  input  logic [NC*2*2-1:0] c_pq_cq01h,
  input  logic [NC-1:0]     c_br_cq01h,
  input  logic [NC*LC-1:0]  c_ckpt_cq01h,
  input  logic [NC*XW-1:0]  c_x_cq01h,
  input  logic [NC-1:0]     c_wset_cq01h,
  input  logic [NC*2-1:0]   c_wnew_cq01h,
  input  logic [NC*FW-1:0]  c_fl_cq03h,
  input  logic [S-1:0]      cwl_cq00h,
  input  logic [S*32-1:0]   cwd_cq01h,
  input  logic [S*6-1:0]    run_cq01h,
  input  logic [S-1:0]      reach_cq01h,
  input  logic [S*3-1:0]    ret_cq01h,
  input  logic [S-1:0]      hold_l_cq00h,
  input  logic [S-1:0]      sq_l_cq00h,
  input  logic [S-1:0]      dq_ev_cq01h,
  input  logic [S-1:0]      rob_en_cq01h,
  input  logic [S-1:0]      occ_cq01h,
  input  logic [S-1:0]      occ_l_cq00h,
  input  logic              rsf_l_cq00h,
  input  logic [N-1:0]      cn_cq01h,
  input  logic [N-1:0]      cy_cq01h,
  input  logic [N-1:0]      fin_cq01h,
  input  logic [$clog2(NR+1)-1:0] flr_cq01h,
  input  logic [$clog2(N-NR+1)-1:0] flm_cq01h,
  input  logic              ctl_notq,
  input  logic              ctl_notq2,
  input  logic              ctl_unow,
  input  logic              ctl_nolt,
  input  logic              ctl_norq,
  input  logic              ctl_pels,
  input  logic              ctl_noprv,
  input  logic              ctl_pwd,
  input  logic              ctl_pnl,
  input  logic              ctl_posk,
  input  logic              ctl_pst,
  input  logic              ctl_rslw,
  input  logic              ctl_rpkl,
  input  logic              ctl_notqa,
  input  logic              ctl_rkep,
  input  logic              ctl_rbl,
  input  logic              ctl_nopb,
  input  logic              ctl_rscd,
  input  logic              ctl_rstd,
  input  logic              ctl_rsrt,
  input  logic              ctl_rqlt,
  input  logic              ctl_fo2,
  input  logic              ctl_rlst,
  input  logic              ctl_pwl,           // the bench's wire to ooe_rat loses lane 0 every 8th group (pw-lost, pw_conserve)
  input  logic              ctl_pkeep,         // ooe_rat's control pend-over-event (CCV_CHECK_RAT)
  input  logic              ctl_cwkeep,        // ooe_rat's control cw-release-kept (CCV_CHECK_RAT)
  input  logic              gfree_l_cq00h,
  input  logic [NG-1:0]     gfree_cq01h,
  input  logic [NG*NSB-1:0] gfree_sec_cq01h,
  input  logic              pfree_l_cq00h,
  input  logic [NP-1:0]     pfree_cq01h,
  // The restore-allocates: ooe_slot's restore load and release, ooe_ratmap's
  // parked layout (piece (f)); rename's rst lead and lanes go to ooe_rat.
  input  logic [S-1:0]      rsl_cq02h,
  input  logic              rsl_l_cq01h,
  input  logic [S-1:0]      pk_l_cq01h,
  input  logic [S-1:0]      rel_cq02h,
  input  logic              pk_v_cq02h,
  input  logic [LS-1:0]     pk_s_cq02h,
  input  logic [AG*2-1:0]   pk_pos_cq02h,
  input  logic [AG*2-1:0]   pk_w_cq02h,
  output logic [S-1:0]      rstl_cq02h,
  output logic [R-1:0]      q_rst_cq03h,
  output logic [S-1:0]      rq_cq02h,
  // ooe_rat's other ports.
  input  logic [S*RP-1:0]   rgl_cq00h,
  input  logic [S*RP-1:0]   rpl_cq00h,
  input  logic [S*RP-1:0]   ret_gwe_cq01h,
  input  logic [S*RP*4-1:0] ret_dst_cq01h,
  input  logic [S*RP*GW-1:0] ret_gname_cq01h,
  input  logic [S*RP-1:0]   ret_pwe_cq01h,
  input  logic [S*RP*2-1:0] ret_pdst_cq01h,
  input  logic [S*RP*PW-1:0] ret_pname_cq01h,
  input  logic [S-1:0]      restore_cq00h,
  input  logic [S*LC-1:0]   restore_ckpt_cq00h,
  input  logic [S-1:0]      squash_cq00h,
  input  logic [S-1:0]      release_cq00h,
  // ooe_rs's registered grant.
  input  logic [P-1:0]      gnt_v_cq03h,
  input  logic [P*W-1:0]    gnt_idx_cq03h,
  output logic [S*R-1:0]    take_cq02h,
  output logic [S-1:0]      sel_cq02h,
  output logic [S*LA-1:0]   al_n_cq02h,
  output logic              fl_l_cq03h,
  output logic              fl_brl_cq03h,
  output logic [R-1:0]      fl_v_cq04h,
  output logic [S*R-1:0]    fl_m_cq04h,
  output logic [R-1:0]      fl_mem_cq04h,
  output logic [R*2-1:0]    fl_rs_cq04h,
  output logic [R-1:0]      fl_gwe_cq04h,
  output logic [R*4-1:0]    fl_dst_cq04h,
  output logic [R*GW-1:0]   fl_gname_cq04h,
  output logic [R*GW-1:0]   fl_gold_cq04h,
  output logic [R*NSB-1:0]  fl_gsec_cq04h,
  output logic [R-1:0]      fl_pwe_cq04h,
  output logic [R*2-1:0]    fl_pdst_cq04h,
  output logic [R*PW-1:0]   fl_pname_cq04h,
  output logic [R*PW-1:0]   fl_pold_cq04h,
  output logic [R-1:0]      fl_pfree_cq04h,
  output logic [R-1:0]      fl_br_cq04h,
  output logic [R*LC-1:0]   fl_ckpt_cq04h,
  output logic [R-1:0]      fl_ptaken_cq04h,
  output logic [R-1:0]      fl_ret_cq04h,
  output logic [R*32-1:0]   fl_gmask_cq04h,
  output logic [R*48-1:0]   fl_pcn_cq05h,
  output logic [R*48-1:0]   fl_tgt_cq05h,
  output logic [R*16-1:0]   fl_pchi_cq04h,
  output logic [R*NSB-1:0]  fl_gnsec_cq04h,
  output logic [R-1:0]      fl_palloc_cq04h,
  output logic [R-1:0]      fl_store_cq04h,
  output logic [R-1:0]      fl_wc_cq04h,
  output logic [R*2-1:0]    fl_wv_cq04h,
  output logic [R-1:0]      q_v_cq03h,
  output logic [R*LS-1:0]   q_slot_cq03h,
  output logic [R*4-1:0]    q_dst_cq03h,
  output logic [R-1:0]      q_gwe_cq03h,
  output logic [R*GW-1:0]   q_gname_cq03h,
  output logic [R*2-1:0]    q_pdst_cq03h,
  output logic [R-1:0]      q_pwe_cq03h,
  output logic [R*PW-1:0]   q_pname_cq03h,
  output logic [R-1:0]      q_br_cq03h,
  output logic [R*LC-1:0]   q_ckpt_cq03h,
  output logic [R*8-1:0]    q_w_cq03h,
  output logic [R*4*GW-1:0] q_g_cq03h,
  output logic [R*4*PW-1:0] q_p_cq03h,
  output logic [P-1:0]      req_l_cq03h,
  output logic [P-1:0]      req_cq04h,
  output logic [P-1:0]      row_prod_cq04h,
  output logic [P*N-1:0]    row_dep_cq04h,
  output logic [2*P*N-1:0]  row_code_cq04h,
  output logic [2*P-1:0]    akind_cq04h,
  output logic [3*P-1:0]    acls_cq04h,
  output logic [P*P-1:0]    grp_dep_cq04h,
  output logic [2*P*P-1:0]  grp_code_cq04h,
  output logic [P*P-1:0]    prv_dep_cq04h,
  output logic [2*P*P-1:0]  prv_code_cq04h,
  output logic [P*(LS+LR)-1:0] tg_cq04h,
  // Each slot's warp, ctaid and warp_in_cta (ooe_slot's levels), and
  // Rename 2's RS payload and home slots per port (piece (a)).
  input  logic [S*5-1:0]    swarp_cq03h,
  input  logic [S*32-1:0]   sctaid_cq03h,
  input  logic [S*5-1:0]    swic_cq03h,
  output logic [P*OOE_PL_EW-1:0] pay_cq05h,
  output logic [P*9-1:0]    home_cq04h,
  output logic [4*8-1:0]    chk_cred_cq04h,
  output logic [S*5-1:0]    chk_unmet_g_cq04h,
  output logic [S*5-1:0]    chk_unmet_p_cq04h,
  output logic [S*5-1:0]    chk_room_g_cq04h,
  output logic [S*5-1:0]    chk_room_p_cq04h
);
  logic [S*MW-1:0]   rat_cq02h;
  logic [S*MW-1:0]   crat_cq02h;
  logic [S*C*MW-1:0] ckpt_cq02h;
  // ooe_rat's capture of the group before last (OI-83 (b)), into the reads.
  logic [R-1:0]      po_v_cq02h, po_gwe_cq02h, po_pwe_cq02h;
  logic [R*LS-1:0]   po_slot_cq02h;
  logic [R*4-1:0]    po_dst_cq02h;
  logic [R*GW-1:0]   po_gname_cq02h;
  logic [R*2-1:0]    po_pdst_cq02h;
  logic [R*PW-1:0]   po_pname_cq02h;
  // decq's head branch fields, slot-major as ooe_rat takes them.
  logic [S*R-1:0]    hbr_cq00h;
  logic [S*R*LC-1:0] hck_cq00h;
  for (genvar s = 0; s < S; s++) begin : g_s
    for (genvar h = 0; h < R; h++) begin : g_h
      assign hbr_cq00h[s * R + h]           = c_br_cq01h[h * S + s];
      assign hck_cq00h[(s * R + h) * LC +: LC] = c_ckpt_cq01h[(h * S + s) * LC +: LC];
    end
  end
  // The rename-to-rat wire (the parent's, as in ccv_ooe). pw-lost (OA 523's
  // conservation control): every 8th group's lane 0 never reaches ooe_rat.
  logic [R-1:0] rat_pw_v_cq03h;
  logic [2:0]   pwl_n;
  always_ff @(posedge ooe_core_clk)
    pwl_n <= ooe_rst_r00h ? 3'd0 : pwl_n + 3'(q_v_cq03h[0]);
  assign rat_pw_v_cq03h = q_v_cq03h & ~R'(ctl_pwl && pwl_n == 3'd7);

  logic [S*16*2-1:0] rat_cw_unused;   // piece (h): rat_tb checks the width table
  logic [S-1:0]      rat_cwl_unused;
  ooe_rat #(.S(S), .A(R), .R(RP), .C(C), .GW(GW), .PW(PW), .GZERO(GZERO), .PZERO(PZERO)) u_rat (
    .ooe_core_clk, .ooe_rst_r00h, .tk_cq00h(take_cq02h), .hbr_cq00h, .hck_cq00h, .rstl_cq00h(rstl_cq02h),
    .pw_v_cq01h(rat_pw_v_cq03h), .pw_slot_cq01h(q_slot_cq03h), .pw_rst_cq01h(q_rst_cq03h), .pw_dst_cq01h(q_dst_cq03h),
    .pw_gwe_cq01h(q_gwe_cq03h), .pw_gname_cq01h(q_gname_cq03h), .pw_pdst_cq01h(q_pdst_cq03h),
    .pw_pwe_cq01h(q_pwe_cq03h), .pw_pname_cq01h(q_pname_cq03h), .pw_br_cq01h(q_br_cq03h),
    .pw_ckpt_cq01h(q_ckpt_cq03h), .rgl_cq00h, .rpl_cq00h, .ret_gwe_cq01h, .ret_dst_cq01h, .ret_gname_cq01h,
    .ret_pwe_cq01h, .ret_pdst_cq01h, .ret_pname_cq01h, .restore_cq00h, .restore_ckpt_cq00h, .squash_cq00h,
    .release_cq00h, .ctl_pkeep, .ctl_cwkeep, .po_v_cq02h, .po_slot_cq02h, .po_dst_cq02h, .po_gwe_cq02h, .po_gname_cq02h,
    .po_pdst_cq02h, .po_pwe_cq02h, .po_pname_cq02h, .rat_cq02h, .crat_cq02h, .ckpt_cq02h,
    // The committed width table (piece (h)) is rat_tb's: idle here.
    .rwl_cq00h('0), .ret_wc_cq01h('0), .ret_wv_cq01h('0), .pkl_cq00h('0), .pk_v_cq01h(1'b0), .pk_s_cq01h('0),
    .pk_w_cq01h('0), .cw_cq02h(rat_cw_unused), .cwl_cq01h(rat_cwl_unused));
  ooe_rename #(.S(S), .R(R), .C(C), .NG(NG), .NP(NP), .GW(GW), .PW(PW), .N(N), .NR(NR), .NU(NU), .G(G), .CT(CT),
               .AG(AG), .AP(AP), .FLG(FLG), .CLG(CLG), .FLP(FLP), .CLP(CLP), .NS(NS)) u_rename (
    .ooe_core_clk, .ooe_rst_r00h, .hv_cq01h, .ha_cq01h, .c_src_cq01h, .c_dst_cq01h, .c_pguard_cq01h,
    .c_pdst_cq01h, .c_pq_cq01h, .c_br_cq01h, .c_ckpt_cq01h, .c_x_cq01h,
    .c_wset_cq01h, .c_wnew_cq01h, .c_fl_cq03h, .cwl_cq00h, .cwd_cq01h,
    .run_cq01h, .reach_cq01h, .ret_cq01h, .hold_l_cq00h, .sq_l_cq00h, .dq_ev_cq01h,
    .rob_en_cq01h, .occ_cq01h, .occ_l_cq00h, .rsf_l_cq00h, .cn_cq01h, .cy_cq01h, .fin_cq01h, .flr_cq01h,
    .flm_cq01h, .rat_cq02h, .po_v_cq02h, .po_slot_cq02h, .po_dst_cq02h, .po_gwe_cq02h, .po_gname_cq02h,
    .po_pdst_cq02h, .po_pwe_cq02h, .po_pname_cq02h, .gfree_l_cq00h, .gfree_cq01h, .gfree_sec_cq01h, .pfree_l_cq00h, .pfree_cq01h,
    .gnt_v_cq03h, .gnt_idx_cq03h, .take_cq02h, .sel_cq02h, .al_n_cq02h, .fl_l_cq03h, .fl_brl_cq03h, .fl_v_cq04h, .fl_m_cq04h,
    .fl_mem_cq04h, .fl_rs_cq04h, .fl_gwe_cq04h, .fl_dst_cq04h, .fl_gname_cq04h, .fl_gold_cq04h, .fl_gsec_cq04h, .fl_pwe_cq04h,
    .fl_pdst_cq04h, .fl_pname_cq04h, .fl_pold_cq04h, .fl_pfree_cq04h, .fl_br_cq04h, .fl_ckpt_cq04h, .fl_ptaken_cq04h,
    .fl_ret_cq04h, .fl_gmask_cq04h, .fl_pcn_cq05h, .fl_tgt_cq05h, .fl_pchi_cq04h, .fl_gnsec_cq04h, .fl_palloc_cq04h,
    .fl_store_cq04h, .fl_wc_cq04h, .fl_wv_cq04h, .q_v_cq03h, .q_slot_cq03h, .q_dst_cq03h, .q_gwe_cq03h, .q_gname_cq03h,
    .q_pdst_cq03h, .q_pwe_cq03h, .q_pname_cq03h, .q_br_cq03h, .q_ckpt_cq03h, .q_w_cq03h, .req_l_cq03h, .req_cq04h,
    .row_prod_cq04h, .row_dep_cq04h, .row_code_cq04h, .akind_cq04h, .acls_cq04h, .grp_dep_cq04h, .grp_code_cq04h, .prv_dep_cq04h,
    .prv_code_cq04h, .tg_cq04h, .swarp_cq03h, .sctaid_cq03h, .swic_cq03h, .pay_cq05h,
    .home_cq04h, .rsl_cq02h, .rsl_l_cq01h, .rel_cq02h, .pk_l_cq01h, .pk_v_cq02h, .pk_s_cq02h, .pk_pos_cq02h, .pk_w_cq02h,
    .rstl_cq02h, .q_rst_cq03h, .rq_cq02h, .q_g_cq03h, .q_p_cq03h, .chk_cred_cq04h, .chk_unmet_g_cq04h,
    .chk_unmet_p_cq04h, .chk_room_g_cq04h, .chk_room_p_cq04h, .ctl_notq, .ctl_notq2, .ctl_unow, .ctl_nolt, .ctl_norq, .ctl_pels, .ctl_noprv, .ctl_pwd, .ctl_pnl, .ctl_posk, .ctl_pst, .ctl_rslw, .ctl_rpkl, .ctl_notqa, .ctl_rkep, .ctl_rbl, .ctl_nopb, .ctl_rscd, .ctl_rstd, .ctl_rsrt, .ctl_rqlt, .ctl_fo2, .ctl_rlst);
endmodule
