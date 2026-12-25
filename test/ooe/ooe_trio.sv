//===-- ooe_trio.sv - ooe_rs, ooe_wake and ooe_sched wired together --===//
//
// The assembled check's top (OA's response OI-45): the three modules with
// every link between them as the design wires it, and the rest as ports
// for test/ooe/trio_tb.cpp to drive from the model. Not a block: a bench
// top, so the per-module benches' frames meet in one clock.
//
// The links: ooe_sched's grant register to ooe_rs's issued register and
// ooe_wake's timers (their own copies); ooe_rs's matrix, line selects and
// valid bits to ooe_sched, and the matrix to ooe_wake's confirmation;
// ooe_wake's lines, leads, issued bits, held misses and miss pulses to
// ooe_sched, and its final bits, held misses and model-frame lead to
// ooe_rs's confirmation; ooe_rs's kind and class per entry, written at
// allocation (OA, re:OI-104), to ooe_wake's timers. ooe_rs and ooe_wake
// share the completion channel,
// the registered squash's frees and its lead.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK ooe_core_clk
`define CCV_RST trio_rst
module ooe_trio #(
  parameter int N  = 62,
  parameter int NR = 30,
  parameter int A  = 4,
  parameter int NC = 4,
  parameter int S  = 4,
  parameter int FB = 1,
  parameter int IRK = 4,     // ooe_sched's idle-R run (RA-17)
  parameter logic [63:0] LAT  = 64'h0000_050c_0000_0703,
  parameter logic [63:0] FAST = 64'h0000_0000_0000_0400,
  parameter logic [23:0] PEN  = 24'h03_02_00,
  parameter int NPEN     = 3,
  parameter int LAT_COPY = 7,
  parameter int LAT_SPEC = ccv_prov_pkg::CCV_LAT_L1_WAKE,      // OA 444: from the parameters
  parameter int LAT_MISS = 1 + ccv_prov_pkg::CCV_LAT_L1_CMPL,  // payload stage + CCV_LAT_L1_CMPL
  parameter int CMPL_DLY = 1,
  parameter int PW = 16,     // the payload's bits (RA-39 (c)): the bench's tag
  parameter int LW = 12,     // the lead slice's bits (RA-31, OA's rev 343): another tag
  parameter int K  = 9,
  localparam int P  = 2 * A,
  localparam int W  = $clog2(N),
  localparam int NM = N - NR,
  localparam int LS = $clog2(S)
) (
  input  logic              ooe_core_clk,
  input  logic              ooe_rst_r00h,
  // Rename's rows (ooe_rs).
  input  logic [P-1:0]      req_l_cq00h,
  input  logic [P-1:0]      req_cq01h,
  input  logic [P-1:0]      row_prod_cq01h,
  input  logic [P*N-1:0]    row_dep_cq01h,
  input  logic [2*P*N-1:0]  row_code_cq01h,
  input  logic [P*P-1:0]    grp_dep_cq01h,
  input  logic [2*P*P-1:0]  grp_code_cq01h,
  input  logic [P*P-1:0]    prv_dep_cq01h,
  input  logic [2*P*P-1:0]  prv_code_cq01h,
  // The registered squash, the completion channel and its hints.
  input  logic [N-1:0]      sqf_cq01h,
  input  logic              sq_l_cq00h,
  input  logic [NC-1:0]     cmpl_l_cq00h,
  input  logic [NC*W-1:0]   cmpl_idx_cq00h,
  input  logic [NC-1:0]     hint_l_cq00h,
  input  logic [NC*W-1:0]   hint_idx_cq01h,
  // Each port's kind and class with its row (ooe_rs writes them at
  // allocation, OA re:OI-104), and the RS payload ooe_wake reads at a grant.
  input  logic [2*P-1:0]    akind_cq01h,
  input  logic [3*P-1:0]    acls_cq01h,
  input  logic [P*PW-1:0]   pay_cq01h,
  input  logic [P*LW-1:0]   lead_cq01h,
  input  logic [P*K-1:0]    home_cq01h,
  input  logic [N-1:0]      prod_cq01h,
  // ooe_sched's other terms.
  input  logic [N*LS-1:0]   slot_cq02h,
  input  logic [S-1:0]      active_cq02h,
  input  logic [N-1:0]      copy_cq02h,
  input  logic              alloc_cq02h,
  input  logic [N-1:0]      vel_cq03h,
  input  logic [N-1:0]      siss_cq03h,
  input  logic [N-1:0]      semp_cq03h,
  input  logic [N*LS-1:0]   sslot_cq03h,
  input  logic [N*9-1:0]    res_cq03h,
  input  logic [NR-1:0]     ret_cq03h,
  input  logic [NR-1:0]     brk_cq03h,
  input  logic              mig_cq02h,
  input  logic [3:0]        cret_cq02h,    // MA-5: MIU credit returns, a lead
  input  logic              rsv_cq02h,     // OA 762: P0 keeps the discard reserve, a lead
  input  logic [N-1:0]      chas_cq03h,
  input  logic [N*W-1:0]    cidx_cq03h,
  input  logic [NR*NR-1:0]  older_r_cq03h,
  input  logic [NM*NM-1:0]  older_m_cq03h,
  input  logic [3:0]        busy_cq03h,
  input  logic [S-1:0]      block_cq03h,
  // A negative control (trio_tb's TRIO_CONTROL): 0 none, 1 no-msd (the
  // held misses never reach ooe_sched), 2 no-miss-lead (no event lead),
  // 3 late-leads (the miss pulses and held misses a cycle late, as flops of
  // their own would give them), 4 no-alloc-lead, 5 no-ret-hold (no ret
  // reaches ooe_sched), 6 no-rep-lead (the bench's alone: it rewrites
  // ooe_sched's ready register enable), 7 no-idle-r (no migration reaches
  // ooe_sched, so RA-17's force never holds R).
  input  logic [2:0]        ctl,
  input  logic              ctl_regrant,  // ooe_sched's regrant control (CCV_CHECK_SCHED)
  input  logic              ctl_nohold,   // and its no-hold control (OA 510)
  input  logic              ctl_mgldrop,  // and its mgl-drop control (OA 780 (m))
  // What the bench compares.
  output logic [N-1:0]      grant_cq04h,
  output logic [K-1:0]      iss_v_cq05h,
  output logic [K*LW-1:0]   iss_lead_cq05h,
  output logic [K*PW-1:0]   iss_pay_cq05h,
  output logic [P-1:0]      gnt_v_cq03h,
  output logic [P*W-1:0]    gnt_idx_cq03h,
  output logic [N-1:0]      valid_cq02h,
  output logic [N*N-1:0]    dep_cq02h,
  output logic [4*N-1:0]    wake_cq02h,
  output logic [N-1:0]      iss_cq02h,
  output logic [N-1:0]      miss_cq02h,
  output logic [N-1:0]      fin_cq02h,
  output logic [N-1:0]      msd_cq02h,
  // ooe_rs's credits for rename (OA-644 (A)): rs_tb checks them.
  output logic [N-1:0]      cn_cq02h,
  output logic [N-1:0]      cy_cq02h,
  output logic [$clog2(NR+1)-1:0]   flr_cq02h,
  output logic [$clog2(N-NR+1)-1:0] flm_cq02h,
  output logic              rsf_l_cq02h
);
  logic [N-1:0]      grant_w;
  logic              gnt_l;    // ooe_sched's grant register's enable, ooe_rs's issue register's lead
  logic [2*N*N-1:0]  code;
  logic [N-1:0]      hcol;
  logic [4*N-1:0]    wtl;
  logic              wml;
  logic [N-1:0]      flt;
  logic [N-1:0]      prod_o;
  logic [2*N-1:0]    kind_w;   // ooe_rs's stored kind and class, to ooe_wake (OA, re:OI-104)
  logic [3*N-1:0]    cls_w;
  // ooe_wake takes the completion's payload a cycle after ooe_rs's stage
  // name for it; both are the channel's payload at the same edge.
  logic [N*K-1:0]  rs_hq;
  logic [N*LW-1:0] rs_lq;
  logic [N*PW-1:0] rs_pq;
  /* verilator lint_off UNUSEDSIGNAL */
  logic [N-1:0] rs_sqf_nc;
  logic         rs_sqfl_nc;
  logic [N-1:0]   rs_vel_nc, rs_emp_nc;   // piece (b): the top's sched inputs (ccv_ooe)
  logic [N*2-1:0] rs_slot_nc;
  logic           rs_alloc_nc;
  /* verilator lint_on UNUSEDSIGNAL */
  // The payload a cycle after its request (OA-643 (A)), as rename sends it.
  logic [P*PW-1:0] pay_cq02h;
  always_ff @(posedge ooe_core_clk) pay_cq02h <= pay_cq01h;
  // ooe_rs's payload is ooe_rspay's, a unit per class (OA 669 (1)).
  logic [A*(A+1)*NR-1:0]     rs_pkr;
  logic [A*(A+1)*(N - NR)-1:0] rs_pkm;
  ooe_rspay #(.NE(NR), .A(A), .PW(PW), .LW(LW), .K(K)) u_rspr (
    .ooe_core_clk, .ooe_rst_r00h, .req_l_cq00h(req_l_cq00h[0 +: A]), .req_cq01h(req_cq01h[0 +: A]),
    .pk_cq02h(rs_pkr), .tst_cq02h('0), .pay_cq02h(pay_cq02h[0 +: A * PW]), .lead_cq01h(lead_cq01h[0 +: A * LW]),
    .home_cq01h(home_cq01h[0 +: A * K]), .gnt_l_cq01h(gnt_l), .gnt_cq01h(grant_cq04h[0 +: NR]),
    .hq_cq02h(rs_hq[0 +: NR * K]), .lq_cq02h(rs_lq[0 +: NR * LW]), .pq_cq02h(rs_pq[0 +: NR * PW]));
  ooe_rspay #(.NE(N - NR), .A(A), .PW(PW), .LW(LW), .K(K)) u_rspm (
    .ooe_core_clk, .ooe_rst_r00h, .req_l_cq00h(req_l_cq00h[A +: A]), .req_cq01h(req_cq01h[A +: A]),
    .pk_cq02h(rs_pkm), .tst_cq02h('0), .pay_cq02h(pay_cq02h[A * PW +: A * PW]), .lead_cq01h(lead_cq01h[A * LW +: A * LW]),
    .home_cq01h(home_cq01h[A * K +: A * K]), .gnt_l_cq01h(gnt_l), .gnt_cq01h(grant_cq04h[NR +: N - NR]),
    .hq_cq02h(rs_hq[NR * K +: (N - NR) * K]), .lq_cq02h(rs_lq[NR * LW +: (N - NR) * LW]), .pq_cq02h(rs_pq[NR * PW +: (N - NR) * PW]));
  ooe_rs #(.N(N), .NR(NR), .A(A), .NC(NC)) u_rs (
    .ooe_core_clk(ooe_core_clk), .ooe_rst_r00h(ooe_rst_r00h),
    .req_l_cq00h(req_l_cq00h), .req_cq01h(req_cq01h), .row_prod_cq01h(row_prod_cq01h),
    .akind_cq01h(akind_cq01h), .acls_cq01h(acls_cq01h),
    .row_dep_cq01h(row_dep_cq01h), .row_code_cq01h(row_code_cq01h),
    .grp_dep_cq01h(grp_dep_cq01h), .grp_code_cq01h(grp_code_cq01h),
    .prv_dep_cq01h(prv_dep_cq01h), .prv_code_cq01h(prv_code_cq01h),
    .sqf_cq01h(sqf_cq01h), .msd_cq01h(msd_cq02h), .cfin_cq01h(fin_cq02h),
    .wtl3_cq00h(flt), .fin_cq00h(fin_cq02h), .gnt_cq01h(grant_cq04h),
    .cmpl_l_cq00h(cmpl_l_cq00h), .cmpl_idx_cq00h(cmpl_idx_cq00h), .sq_l_cq00h(sq_l_cq00h),
    .gnt_v_cq03h(gnt_v_cq03h), .gnt_idx_cq03h(gnt_idx_cq03h), .valid_out_cq02h(valid_cq02h),
    .dep_cq02h(dep_cq02h), .code_cq02h(code), .prod_o_cq02h(prod_o), .hcol_cq02h(hcol),
    .kind_o_cq02h(kind_w), .cls_o_cq02h(cls_w),
    .gnt_l_cq01h(gnt_l), .pkr_o_cq02h(rs_pkr), .pkm_o_cq02h(rs_pkm), .tsr_o_cq02h(), .tsm_o_cq02h(),
    .tg_cq01h('0), .alo_cq01h('0), .sq_e_cq00h('0), .sqm_cq01h('0),   // no squash decode: rs_tb's
    .sqf_o_cq02h(rs_sqf_nc), .sqf_l_cq01h(rs_sqfl_nc),
    .cn_o_cq02h(cn_cq02h), .cy_o_cq02h(cy_cq02h), .flr_o_cq02h(flr_cq02h), .flm_o_cq02h(flm_cq02h),
    .rsf_l_cq02h(rsf_l_cq02h),
    .vel_o_cq02h(rs_vel_nc), .emp_o_cq02h(rs_emp_nc), .slot_o_cq02h(rs_slot_nc), .alloc_o_cq01h(rs_alloc_nc));
  // The RS read and the issue and payload registers, ooe_rcupl's and
  // ooe_mempl's since OA 435 (2)(3) (pl_tb checks those): the bench keeps
  // them here, the read through ooe_rsread and the registers clocked as
  // they were, so the issue check stands as it was.
  logic [N-1:0]    rs_gd;
  logic [K-1:0]    rs_lv, rs_pv;
  logic [K*LW-1:0] rs_le;
  logic [K*PW-1:0] rs_pe;
  logic            rs_ien, rs_ien2, rs_rst;
  ooe_rsread #(.N(N), .K(K), .K0(0), .KS(K), .E0(0), .E1(N), .W(LW)) u_rd_l (
    .g_cq01h(grant_cq04h), .h_cq01h(rs_hq), .q_cq01h(rs_lq), .v_cq01h(rs_lv), .e_cq01h(rs_le));
  ooe_rsread #(.N(N), .K(K), .K0(0), .KS(K), .E0(0), .E1(N), .W(PW)) u_rd_p (
    .g_cq01h(rs_gd), .h_cq01h(rs_hq), .q_cq01h(rs_pq), .v_cq01h(rs_pv), .e_cq01h(rs_pe));
  always_ff @(posedge ooe_core_clk) rs_rst <= ooe_rst_r00h;
  always_ff @(posedge ooe_core_clk) begin
    if (rs_rst) begin
      rs_ien  <= 1'b0;
      rs_ien2 <= 1'b0;
      iss_v_cq05h <= '0;
      rs_gd <= '0;
    end else begin
      rs_ien  <= gnt_l;
      rs_ien2 <= rs_ien;
      if (rs_ien) iss_v_cq05h <= rs_lv;
      if (rs_ien) rs_gd <= grant_cq04h;
    end
    if (rs_ien)  iss_lead_cq05h <= rs_le;
    if (rs_ien2) iss_pay_cq05h  <= rs_pe;
  end
  `CCV_ASSERT(trio_late_read, !rs_ien2 || rs_pv == iss_v_cq05h)
  ooe_wake #(.N(N), .LAT(LAT), .FAST(FAST), .PEN(PEN), .NPEN(NPEN), .LAT_COPY(LAT_COPY),
             .LAT_SPEC(LAT_SPEC), .LAT_MISS(LAT_MISS), .CMPL_DLY(CMPL_DLY), .NC(NC)) u_wake (
    .ooe_core_clk(ooe_core_clk), .ooe_rst_r00h(ooe_rst_r00h),
    .grant_cq01h(grant_w), .kind_cq01h(kind_w), .cls_cq01h(cls_w), .prod_cq01h(prod_cq01h),
    .cmpl_l_cq00h(cmpl_l_cq00h), .cmpl_idx_cq01h(cmpl_idx_cq00h),
    .hint_l_cq00h(hint_l_cq00h), .hint_idx_cq01h(hint_idx_cq01h),
    .dep_cq01h(dep_cq02h), .sqf_cq01h(sqf_cq01h), .sq_l_cq00h(sq_l_cq00h),
    .wake_cq02h(wake_cq02h), .miss_cq02h(miss_cq02h), .fin_cq02h(fin_cq02h), .iss_cq02h(iss_cq02h),
    .msd_cq02h(msd_cq02h), .wtl_cq02h(wtl), .flt_cq02h(flt), .wml_cq02h(wml));
  // The control's view of what reaches ooe_sched.
  logic [N-1:0] msd_q, mis_q, s_msd, s_mis;
  logic         s_wml, s_alloc;
  logic [NR-1:0] s_ret;
  logic          s_mig;
  always_ff @(posedge ooe_core_clk) begin
    msd_q <= msd_cq02h;
    mis_q <= miss_cq02h;
  end
  always_comb begin
    s_msd   = ctl == 3'd1 ? '0 : ctl == 3'd3 ? msd_q : msd_cq02h;
    s_mis   = ctl == 3'd3 ? mis_q : miss_cq02h;
    s_wml   = ctl == 3'd2 ? 1'b0 : wml;
    s_alloc = ctl == 3'd4 ? 1'b0 : alloc_cq02h;
    s_ret   = ctl == 3'd5 ? '0 : ret_cq03h;
    s_mig   = ctl == 3'd7 ? 1'b0 : mig_cq02h;
  end
  // V-65 (OA's response OI-45 (1)): ooe_sched's issued after an edge,
  // formed from its own replay rule, is ooe_rs's issued register after
  // that edge, on every valid entry the edge does not free; except a grant
  // ooe_sched replays at its own edge (granted on a stale ready bit), which
  // ooe_rs takes as issued and replays at the next edge.
  logic         trio_rst;
  logic [N-1:0] ise_q, fre_q, gr_q, gr_q2;
  always_ff @(posedge ooe_core_clk) begin
    trio_rst <= ooe_rst_r00h;
    ise_q    <= u_sched.ise_cq02h;
    fre_q    <= u_rs.free_cq02h;
    gr_q     <= u_sched.gnt_cq04h & u_sched.rep_cq02h;
    gr_q2    <= gr_q;
  end
  `CCV_ASSERT(v65_issued, ctl != 3'd0 || ((ise_q ^ u_rs.iss_cq02h) & valid_cq02h & ~fre_q & ~gr_q) == '0)
  `CCV_ASSERT(v65_stale_grant, ctl != 3'd0 || (gr_q2 & u_rs.iss_cq02h & ~grant_cq04h) == '0)
  ooe_sched #(.N(N), .NR(NR), .S(S), .FB(FB), .IRK(IRK)) u_sched (
    .ooe_core_clk(ooe_core_clk), .ooe_rst_r00h(ooe_rst_r00h),
    .dep_cq02h(dep_cq02h), .code_cq02h(code), .wake_cq02h(wake_cq02h), .valid_cq02h(valid_cq02h),
    .iss_cq02h(iss_cq02h), .slot_cq02h(slot_cq02h), .active_cq02h(active_cq02h), .copy_cq02h(copy_cq02h),
    .msd_cq02h(s_msd), .mis_cq02h(s_mis), .fin_cq02h(fin_cq02h), .prod_cq02h(prod_o), .wtl_cq02h(wtl), .wml_cq02h(s_wml),
    .alloc_cq02h(s_alloc),
    .vel_cq03h(vel_cq03h), .siss_cq03h(siss_cq03h), .semp_cq03h(semp_cq03h), .sslot_cq03h(sslot_cq03h),
    .res_cq03h(res_cq03h), .chas_cq03h(chas_cq03h), .cidx_cq03h(cidx_cq03h),
    .older_r_cq03h(older_r_cq03h), .older_m_cq03h(older_m_cq03h), .busy_cq03h(busy_cq03h),
    .block_cq03h(block_cq03h), .ret_cq03h(s_ret), .brk_cq03h(brk_cq03h), .mig_cq02h(s_mig), .cret_cq02h(cret_cq02h), .rsv_cq02h(rsv_cq02h),
    .grant_cq04h(grant_cq04h), .grant_w_cq04h(grant_w), .gnt_l_cq04h(gnt_l), .mgl_cq03h(), .ctl_regrant(ctl_regrant), .ctl_nohold(ctl_nohold), .ctl_mgldrop(ctl_mgldrop));
endmodule
`undef CCV_CLK
`undef CCV_RST
