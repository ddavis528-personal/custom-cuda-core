"""wake.py <rau_ctx.sv>: rau_ctx's channel ends, the last pass of build.sh.

WA re:WI-108 (WA tab rev 241), WI-106 (i) and (6):
  - eight wakes, one (* keep *) flop a port, one gate of 8, reset to 1:
    the trio and demote on rau_ctx's own level C (a context not FREE, or an
    admission pending); alloc, cta, syu and launch on rau_intake's level I,
    which lands first in an input flop captured every cycle, so each wake
    gate's enable reads own flops only (CG-5);
  - the five credits rau_ctx takes (status, drained, mig_done, miu_ready,
    syu_ready) at landing, one (* keep *) flop each loaded from the landing
    valid, so a credit leaves the cycle after the valid is presented
    (rau stays no_flop in params/links.json; RA-43);
  - the same five channels' stalls, constant 0: RAU never stalls a sender.
Mutants (the wake checker's controls, WI-107/108): CCV_MUT_WAKE_RST0 resets
the wakes to 0 (c1). Control c2 (the I ports on C) is the parent's wiring:
ccv_rau's CCV_MUT_WAKE_OWN ties sibi_ca01h to rau_ctx's own C level.
"""
import sys

p = sys.argv[1]
s = open(p).read()


def rep(a, b):
    global s
    if s.count(a) != 1:
        raise SystemExit("wake.py: count %d != 1: %s" % (s.count(a), a))
    s = s.replace(a, b)


rep("  output logic [NW-1:0]        clive_ca02h,\n",
    "  output logic [NW-1:0]        clive_ca02h,\n"
    "  // ---- channel ends (WA re:WI-108; WI-106 (i), (6)) ----\n"
    "  input  logic                 sibi_ca01h,     // rau_intake's level I (a grid live, or a beat or event pending)\n"
    "  output logic                 wk_ao_ca02h,    // ccv_rau_ooe_alloc's wake (I)\n"
    "  output logic                 wk_mc_ca02h,    // ccv_rau_miu_cta's wake (I)\n"
    "  output logic                 wk_sy_ca02h,    // ccv_rau_syu_alloc's wake (I)\n"
    "  output logic                 wk_fl_ca02h,    // ccv_rau_fet_launch's wake (I)\n"
    "  output logic                 wk_dm_ca02h,    // ccv_rau_ooe_demote's wake (C)\n"
    "  output logic                 wk_rm_ca02h,    // ccv_rau_rcu_mig's wake (C)\n"
    "  output logic                 wk_fm_ca02h,    // ccv_rau_fet_mig's wake (C)\n"
    "  output logic                 wk_pm_ca02h,    // ccv_rau_pca_mig's wake (C)\n"
    "  output logic                 cr_st_ca01h,    // ccv_ooe_rau_status's credit, at landing\n"
    "  output logic                 cr_dr_ca01h,    // ccv_ooe_rau_drained's credit\n"
    "  output logic                 cr_md_ca01h,    // ccv_pca_rau_mig_done's credit\n"
    "  output logic                 cr_sy_ca01h,    // ccv_syu_rau_ready's credit\n"
    "  output logic                 cr_mr_ca01h,    // ccv_miu_rau_ready's credit\n"
    "  output logic                 sl_st_ca01h,    // the same five channels' stalls: constant 0\n"
    "  output logic                 sl_dr_ca01h,\n"
    "  output logic                 sl_md_ca01h,\n"
    "  output logic                 sl_sy_ca01h,\n"
    "  output logic                 sl_mr_ca01h,\n")

BODY = """
  // ---- channel ends (WA re:WI-108; WI-106 (i), (6)) ------------------------
  // The sibling level's input flop, captured every cycle: the I wakes' gate
  // reads it, never the port (CG-5). Counted in the module's allowance.
  logic sibi_q_ca02h;
  always_ff @(posedge rau_core_clk) sibi_q_ca02h <= sibi_ca01h;
  // C: a context not FREE, or an admission pending (both own flops)
  logic wkc_ca02h;
  assign wkc_ca02h = (|live_dv_ca02h) | apq_q_ca02h;
  logic wki_ca02h;
  assign wki_ca02h = sibi_q_ca02h;
  logic wkr_ca02h;   // the wakes' reset value: 1, held through reset
`ifdef CCV_MUT_WAKE_RST0   // control c1
  assign wkr_ca02h = 1'b0;
`else
  assign wkr_ca02h = 1'b1;
`endif
  (* keep *) logic wkdm_q_ca02h, wkrm_q_ca02h, wkfm_q_ca02h, wkpm_q_ca02h;
  (* keep *) logic wkao_q_ca02h, wkmc_q_ca02h, wksy_q_ca02h, wkfl_q_ca02h;
  // one gate of 8 (CG-4): a flop whose level did not change reloads its value
  logic wkp_en_ca02h;
  assign wkp_en_ca02h = (wkc_ca02h ^ wkdm_q_ca02h) | (wki_ca02h ^ wkao_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      wkdm_q_ca02h <= wkr_ca02h; wkrm_q_ca02h <= wkr_ca02h; wkfm_q_ca02h <= wkr_ca02h; wkpm_q_ca02h <= wkr_ca02h;
      wkao_q_ca02h <= wkr_ca02h; wkmc_q_ca02h <= wkr_ca02h; wksy_q_ca02h <= wkr_ca02h; wkfl_q_ca02h <= wkr_ca02h;
    end else if (wkp_en_ca02h) begin
      wkdm_q_ca02h <= wkc_ca02h; wkrm_q_ca02h <= wkc_ca02h; wkfm_q_ca02h <= wkc_ca02h; wkpm_q_ca02h <= wkc_ca02h;
      wkao_q_ca02h <= wki_ca02h; wkmc_q_ca02h <= wki_ca02h; wksy_q_ca02h <= wki_ca02h; wkfl_q_ca02h <= wki_ca02h;
    end
  end
  assign wk_dm_ca02h = wkdm_q_ca02h;
  assign wk_rm_ca02h = wkrm_q_ca02h;
  assign wk_fm_ca02h = wkfm_q_ca02h;
  assign wk_pm_ca02h = wkpm_q_ca02h;
  assign wk_ao_ca02h = wkao_q_ca02h;
  assign wk_mc_ca02h = wkmc_q_ca02h;
  assign wk_sy_ca02h = wksy_q_ca02h;
  assign wk_fl_ca02h = wkfl_q_ca02h;
  // credits at landing: one flop each from the landing valid (counted in the
  // allowance: CG-5 bars the input valid as an enable)
  (* keep *) logic ckst_q_ca01h, ckdr_q_ca01h, ckmd_q_ca01h, cksy_q_ca01h, ckmr_q_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      ckst_q_ca01h <= 1'b0; ckdr_q_ca01h <= 1'b0; ckmd_q_ca01h <= 1'b0; cksy_q_ca01h <= 1'b0; ckmr_q_ca01h <= 1'b0;
    end else begin
      ckst_q_ca01h <= stv_ca00h; ckdr_q_ca01h <= drv_ca00h; ckmd_q_ca01h <= mdv_ca00h;
      cksy_q_ca01h <= syv_ca00h; ckmr_q_ca01h <= mrv_ca00h;
    end
  end
  assign cr_st_ca01h = ckst_q_ca01h;
  assign cr_dr_ca01h = ckdr_q_ca01h;
  assign cr_md_ca01h = ckmd_q_ca01h;
  assign cr_sy_ca01h = cksy_q_ca01h;
  assign cr_mr_ca01h = ckmr_q_ca01h;
  assign sl_st_ca01h = 1'b0;
  assign sl_dr_ca01h = 1'b0;
  assign sl_md_ca01h = 1'b0;
  assign sl_sy_ca01h = 1'b0;
  assign sl_mr_ca01h = 1'b0;

endmodule
"""
rep("\nendmodule\n", BODY)
open(p, "w").write(s)
