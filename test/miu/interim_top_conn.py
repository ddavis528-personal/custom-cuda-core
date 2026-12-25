"""interim_top_conn.py: ccv_miu's connection table (MI-261), read by
test/miu/gen-interim-top.py. The form is DI's (test/dcu/interim_top_conn.py).

CONN maps each child input "inst.port" to (expr, note); OUT maps each block
output to (expr, note). Expressions (gen-interim-top.py, Gen.resolve):
  "inst.port"        counts decide: same count, same index; x1 sink from xN,
                     the concat (highest index first); xN sink from x1, the
                     i-th slice if the width is N x, else a broadcast.
                     "inst[k].port" names one instance. A slice may follow
                     ("[8:3]", "[{i}*8 +: 8]") on a x1 source or one instance.
  "top:<verilog>"    a block input expression ({i}: the sink's index)
  "cats:<tpl>"       concat over s = 3..0; "catb:<tpl>" over b = 7..0
  "cat:[e1, e2]"     concat, MSB first ("tp:<n>", "0:<n>" inside it)
  "tp"               a test port (no child drives it yet)
  "0"                tie low
{i} is the sink's index; for a x16 sink (agu, ext: i = 4*slot + octet) {is}
is its address (data) slot and {iu} its lane octet. Notes cite the child's
header (rtl/miu/miu_<name>.sv); "??" marks a guess or an open question.

Layouts the expressions lean on (cited headers):
  miu_mq's A1 view, an entry's 63 bits, LSB first (miu_pair, miu_mq's MOP):
    xfer_signed [0], xfer_size [2:1], local_form [3], arg_slot [7:4],
    slot_form [8], ordering [13:9], space [14], scale_en [15], disp [44:16],
    pipes [48:45], chwidth [50:49], mem_op [54:51], cta_slot [57:55],
    warp_id [62:58].
  miu_mq's HI view, an entry's 64 bits: {rob_tag, done_row, rs_idx,
    phys_dst, dst_pos, phys_pred, issue_mask}; issue_mask its low 32.
  miu_pair's a1x: {b2, b4, sh2, sh1} at [k*4 +: 4].
  miu_agu8's va: lane l's 50-bit sum at [l*50 +: 50]; VA[47:7] its [7 +: 41].
  A record's copy (rec_top.sv): record r's {miu_rec cp (73), miu_rec_rg cl
    (224)} at [r*297 +: 297].
"""

NS, NE, NR = 4, 40, 8


def _cat(items):
    return "cat:[" + ", ".join(items) + "]"


# Every lane's 50-bit sum, sliced, slot-major (agu i = 4*slot + octet).
def _agu_lanes(lo, w):
    return _cat(["agu[%d].va_cm06h[%d +: %d]" % (i, l * 50 + lo, w)
                 for i in reversed(range(16)) for l in reversed(range(8))])


# A record's copy, as miu_late and miu_rsp read it (rec_top.sv's cp_cm02h).
CP = _cat([x for r in reversed(range(NR))
           for x in ("rec.cp_cm02h[%d +: 73]" % (r * 73), "rg.cl_cm02h[%d +: 224]" % (r * 224))])

# FRAME: a child's stage offset in ccv_miu's frame (M = 00, H = 05, A2 =
# 06, H+2 = 07, R1 = 12, R2 = 13), each from the child's own header, never
# a solver (MA 631: retag, declare only real loops). cap, pair, form, agu,
# lead, cred, a2, tlb, ids, mq, hitq, rcap, rsp, ext and out count from M
# = 00 already (offset 0):
#   pass +2: "its 02 is H-1": the candidates offered to A1 at H-1 (04),
#            miu_tlb's pass port counting from pv here 02 (its pl_cm06h).
#   rec, rg, snd +5: "the A1 spend at 00, the A2 flops and every other
#            input at 01, the state at 02" (H = 05, A2 = 06).
#   late +9: miu_out "miu_late's own 04 (its valid) is 13 here and its
#            payload 14; its lead (dl) 12".
# Second frames inside one module stay loops, declared in
# rtl/miu/ccv_miu.feedback.json: miu_tlb's pass port (its 06 is pass's 02,
# block 04; the result back at its 09/10), miu_ids' read side (the read
# 05 is R2, miu_rcap's 13), miu_rec_rg's query (qv at 00 is miu_hitq's 09),
# miu_late's and miu_rec_rg's back ports (bv at 00 is miu_rsp's 13), and
# miu_mq's state ports at 00 (fed from flops at 02 to 08). The rest are the
# loops proper: the credit gate (cred ge -> lead, pass), the TLB pass port,
# the request/pick (snd -> pass), ids' re-ask offer (ids -> pass), the
# record free (late fr -> rec/rg/snd), the launch's used (lead ud -> pass),
# the failures (a2 pd -> rec/rg).
FRAME = {"pass": 2, "rec": 5, "rg": 5, "snd": 5, "late": 9}

M = "top:ooe_miu_memop_s{s}"
A = "top:rcu_miu_addr_s{i}"
NOLEAVE = "no module drives the hit path's leave yet (A1 spend, A2 leave: MA-53's writer)"

CONN = {
    # ---- miu_cap x4 (i = address slot) --------------------------------------
    "cap.av_cm03h":   (A + "_valid", "cap: rcu_miu_addr_s<k>_valid, the valid in V"),
    "cap.am_cm04h":   (A + "_payload.active_mask", "cap: payload.active_mask, V+1"),
    "cap.base_cm04h": (A + "_payload.base_per_lane", "cap: payload.base_per_lane"),
    "cap.idx_cm04h":  (A + "_payload.index_per_lane", "cap: payload.index_per_lane"),

    # ---- miu_pair x1 ----------------------------------------------------------
    "pair.mv_cm00h":  ("cats:" + M + "_valid", "pair: ccv_ooe_miu_memop, the memop's valid on slot j at M"),
    "pair.mp_cm01h":  ("cats:" + M + "_payload.pipes", "pair: the payload's pipes at M + 1, slot j's at [j*NS]"),
    "pair.me_cm01h":  ("mq.me_cm01h", "pair: the MQ entry miu_mq allocates the memop on slot j"),
    "pair.mqa_cm02h": ("mq.a1_cm02h", "pair: miu_mq's held A1 view"),
    "pair.av_cm03h":  ("cats:top:rcu_miu_addr_s{s}_valid", "pair: ccv_rcu_miu_addr's valid at V (miu_cap's av), the assertion's"),

    # ---- miu_form x1 ----------------------------------------------------------
    "form.ctv_cm01h": ("top:rau_miu_cta_valid", "form: ccv_rau_miu_cta, its valid leading its fields by a cycle"),
    "form.ctc_cm02h": ("top:rau_miu_cta_payload.cta_slot", "form: cta_slot"),
    "form.ctl_cm02h": ("top:rau_miu_cta_payload.local_base", "form: local_base"),
    "form.fv_cm01h":  ("tp", "form: the window fill; 'Not here yet: the window fill's source (miu_rsp, a launch-block line's window words)'"),
    "form.fc_cm02h":  ("tp", "form: window fill, not built"),
    "form.fm_cm02h":  ("tp", "form: window fill, not built"),
    "form.fw_cm03h":  ("tp", "form: window fill, not built"),
    "form.pen_cm03h": ("pair.pen_cm03h", "form: 'a row pairs now': miu_pair's pen, its row-rp enable from |mv_q's delay, straight from a flop (MA 706)"),
    "form.pe_cm04h":  ("pair.pe_cm04h", "form: slot k's entry at H-1: miu_pair's pe, a (* keep *) copy of its pe_q flops (MA 706)"),
    "form.mqa_cm02h": ("mq.a1_cm02h", "form: miu_mq's A1 view"),
    "form.mqi_cm02h": (_cat(["mq.hi_cm02h[%d +: 32]" % (e * 64) for e in reversed(range(NE))]),
                       "form: miu_mq's issue masks, entry e's at [e*IW]: the HI view's low 32 bits (issue_mask)"),

    # ---- miu_agu8 x16 (i = 4*slot + octet) ------------------------------------
    "agu.v_cm04h":      ("cap[{is}].v_cm04h", "agu: miu_cap's valid a cycle on"),
    "agu.am_cm05h":     ("cap[{is}].am_cm05h[{iu}*8 +: 8]", "agu: the octet's lanes from miu_cap, active_mask"),
    "agu.base_cm05h":   ("cap[{is}].base_cm05h[{iu}*256 +: 256]", "agu: the octet's base_per_lane (miu_cap)"),
    "agu.idx_cm05h":    ("cap[{is}].idx_cm05h[{iu}*256 +: 256]", "agu: the octet's index_per_lane (miu_cap)"),
    "agu.disp_cm05h":   ("pair.a1f_cm05h[{is}*63+16 +: 29]", "agu: the slot's memop fields from miu_pair: disp (A1 view [44:16])"),
    "agu.shared_cm05h": ("pair.a1f_cm05h[{is}*63+14]", "agu: space (A1 view [14]): 0 .global, 1 .shared"),
    "agu.sh1_cm05h":    ("pair.a1x_cm05h[{is}*4+0]", "agu: decoded by miu_pair: a1x {b2, b4, sh2, sh1}"),
    "agu.sh2_cm05h":    ("pair.a1x_cm05h[{is}*4+1]", "agu: miu_pair's a1x"),
    "agu.b4_cm05h":     ("pair.a1x_cm05h[{is}*4+2]", "agu: miu_pair's a1x"),
    "agu.b2_cm05h":     ("pair.a1x_cm05h[{is}*4+3]", "agu: miu_pair's a1x"),
    "agu.win_cm05h":    ("form.win_cm05h[{i}*32 +: 32]", "agu: miu_form's win, this octet's copy ((k*NO + u)*32)"),
    "agu.sl_cm05h":     ("form.sl_cm05h[{i}]", "agu: miu_form's sl, this octet's copy"),
    "agu.fs_cm05h":     ("form.fs_cm05h[{is}*3 +: 3]", "agu: miu_form's {elig, local, slot}"),
    "agu.wh_cm05h":     ("form.wh_cm05h[{is}*32 +: 32]", "agu: miu_form's W >> k"),
    "agu.dh_cm05h":     ("form.dh_cm05h[{is}*32 +: 32]", "agu: miu_form's lane d one-hot"),
    "agu.bw_cm05h":     ("cap[{is}].base_cm05h", "agu: every lane's base, for O-83's decision on lane d (miu_cap's)"),

    # ---- miu_lead x1 ----------------------------------------------------------
    "lead.v_cm04h":     ("cap.v_cm04h", "lead: miu_cap's valids a cycle on"),
    "lead.ld_cm05h":    ("tp", "lead: 'slot s may launch first-pass lookups (a global load on its first A1 ...)': ?? no producer; nearest pair.a1v_cm05h (every paired memop, not only a global load)"),
    "lead.pipes_cm05h": ("cats:pair.a1f_cm05h[{s}*63+45 +: 4]", "lead: the slot's memop fields (miu_pair's flops): pipes (A1 view [48:45])"),
    "lead.dq_cm05h":    ("pair.a1q_cm05h", "lead: per quarter a copy of {sh2, sh1, disp[15:0]} (miu_pair's a1q)"),
    "lead.am_cm05h":    ("cap.am_cm05h", "lead: every lane's operands (miu_cap's flops): the mask"),
    "lead.base_cm05h":  ("cap.base_cm05h", "lead: miu_cap's base"),
    "lead.idx_cm05h":   (_cat(["cap[%d].idx_cm05h[%d +: 16]" % (s, l * 32)
                               for s in reversed(range(NS)) for l in reversed(range(32))]),
                         "lead: the index's low 16 bits per lane (miu_cap's idx)"),
    "lead.fs_cm05h":    ("form.fs_cm05h", "lead: the forms (miu_form's flops at H)"),
    "lead.wh_cm05h":    ("form.wh_cm05h", "lead: miu_form"),
    "lead.dh_cm05h":    ("form.dh_cm05h", "lead: miu_form"),
    "lead.rk_cm05h":    ("form.rk_cm05h", "lead: {ctx, hi + 1, hi, lo8, bl}, miu_form's"),
    "lead.ge1_cm05h":   ("cred.ge1_cm07h", "lead: the gate (miu_cred's flops); the credit loop A1-launch-spend-gate, closed at miu_lead's port (miu_cred header)"),
    "lead.ge2_cm05h":   ("cred.ge2_cm07h", "lead: the gate (miu_cred's flops)"),
    "lead.cv_cm04h":    ("pass.cv_cm02h", "lead: miu_pass's candidates at H-1 (pass counts its own stages: its 02 is H-1)"),
    "lead.tq_cm05h":    ("pass.tq_cm03h", "lead: miu_pass's flop of its take at H"),
    "lead.ca_cm05h":    ("pass.ca_cm02h", "lead: the register's PA line"),
    "lead.cf_cm05h":    ("pass.cf_cm02h", "lead: candidate fold"),
    "lead.ck_cm05h":    ("pass.ck_cm02h", "lead: candidate kind"),
    "lead.ct_cm05h":    ("pass.ct_cm02h", "lead: candidate tag"),
    "lead.ce_cm05h":    ("pass.ce_cm02h", "lead: candidate MQ entry"),
    "lead.cr_cm05h":    ("pass.cr_cm02h", "lead: a re-ask"),
    "lead.ci_cm05h":    ("pass.ci_cm02h", "lead: a re-ask's id"),

    # ---- miu_cred x1 ----------------------------------------------------------
    "cred.a1v_cm05h": ("pair.a1v_cm05h", "cred: slot k holds a memop (miu_pair's valid)"),
    "cred.sv_cm06h":  ("lead.qv_cm06h", "cred: slot k's valid launched (miu_lead's flops; qv: 'DCU and miu_cred's spend')"),
    "cred.sb_cm06h":  ("cats:lead.lsi_cm06h[{s}*9 +: 3]", "cred: slot k's bank: lead_set_index's low BW bits (miu_lead's lsi) ?? lsi is named for the first pass's req; a pass's bank should ride it too"),
    "cred.ss_cm06h":  ("0", "cred: a store's spend: 'slice 2: tie to 0'"),
    "cred.rv_cm07h":  ("a2.dr_cm07h", "cred: A2 dropped slot k's lookup (miu_a2's flops)"),
    "cred.rb_cm07h":  ("tp", "cred: the dropped lookup's bank (miu_a2's flops): ?? miu_a2 has no bank output (its pa_cm07h[k*48+7 +: 3] would be PA[9:7], the bank, as a slice per slot)"),
    "cred.cv_cm04h":  ("top:dcu_miu_cred_valid", "cred: ccv_dcu_miu_cred, the valid in V"),
    "cred.er_cm05h":  ("top:dcu_miu_cred_payload.ent_ret", "cred: ent_ret"),
    "cred.dr_cm05h":  ("top:dcu_miu_cred_payload.std_ret", "cred: std_ret"),

    # ---- miu_pass x1 ----------------------------------------------------------
    "pass.mv_cm00h":   ("cats:" + M + "_valid", "pass: a memop on arrival slot j (the lead of miu_mq's allocation)"),
    "pass.me_cm01h":   ("mq.me_cm01h", "pass: its entry (miu_mq's allocation)"),
    "pass.mp_cm01h":   ("cats:" + M + "_payload.pipes", "pass: its pipes, the footprint (as miu_pair's mp)"),
    "pass.rg_cm01h":   ("tp", "pass: a drain whose N_drain guard fired: stores, not built"),
    "pass.rf_cm01h":   ("snd.rf_cm02h", "pass: a window fill or a later pass (miu_snd's rf, per entry)"),
    "pass.rd_cm01h":   ("tp", "pass: another drain: stores, not built"),
    "pass.va_cm01h":   ("snd.va_cm02h", "pass: entry e's line (miu_snd's va)"),
    "pass.kd_cm01h":   ("0", "pass: entry e's kind: miu_snd requests K_LATER (0) alone ('miu_pass's rf class, kind K_LATER'); fills and drains will need their kinds"),
    "pass.tg_cm01h":   ("snd.rt_cm02h", "pass: the pass tag {record, L} (miu_snd's rt)"),
    "pass.rm_cm01h":   ("snd.rm_cm02h", "pass: rf, a further request stands"),
    "pass.vn_cm01h":   ("snd.vn_cm02h", "pass: the request after va's"),
    "pass.tn_cm01h":   ("snd.tn_cm02h", "pass: and its tag"),
    "pass.p1_cm01h":   ("snd.p1_cm02h", "pass: way 1 beside va"),
    "pass.va1_cm01h":  ("snd.va1_cm02h", "pass: way 1's line in page, VA[15:7] (miu_snd's va1, its whole net since MA 705 (f): miu_pass takes VA[47:7] and reads [8:0])"),
    "pass.rt1_cm01h":  ("snd.rt1_cm02h", "pass: way 1's tag"),
    "pass.pn1_cm01h":  ("snd.pn1_cm02h", "pass: way 1 beside vn"),
    "pass.vn1_cm01h":  ("snd.vn1_cm02h", "pass: vn's way 1 line in page, VA[15:7] (miu_snd's vn1, its whole net likewise)"),
    "pass.tn1_cm01h":  ("snd.tn1_cm02h", "pass: its tag"),
    "pass.xv_cm01h":   ("ids.xv_cm06h", "pass: miu_ids' offers, one a quarter (its flops)"),
    "pass.xi_cm01h":   ("ids.xi_cm06h", "pass: the id"),
    "pass.xl_cm01h":   ("ids.xl_cm06h", "pass: its line"),
    "pass.xt_cm01h":   ("ids.xt_cm06h", "pass: its tag"),
    "pass.xe_cm01h":   ("ids.xe_cm06h", "pass: its MQ entry"),
    "pass.wv_cm00h":   ("tp", "pass: the walker's read: walker not built"),
    "pass.wpa_cm01h":  ("tp", "pass: the walker's PA line: walker not built"),
    "pass.wf_cm01h":   ("tp", "pass: the walker's fold: walker not built"),
    "pass.pg_cm01h":   ("tlb.pg_cm09h", "pass: miu_tlb's pass port: grant ('pg_cm09h is pg_cm01h here')"),
    "pass.ph_cm01h":   ("tlb.ph_cm10h", "pass: result hit"),
    "pass.pp_cm01h":   ("tlb.pp_cm10h", "pass: PPN"),
    "pass.pf_cm01h":   ("tlb.pf_cm10h", "pass: fold"),
    "pass.own_cm01h":  ("pair.own_cm04h", "pass: A1 owns slot k next cycle (miu_pair's H-1 flop)"),
    "pass.ge1_cm01h":  ("cred.ge1_cm07h", "pass: miu_cred's gate"),
    "pass.ge2_cm01h":  ("cred.ge2_cm07h", "pass: miu_cred's gate"),
    "pass.used_cm01h": ("lead.ud_cm06h", "pass: miu_lead's flop of last cycle's launches (ud)"),

    # ---- miu_tlb x1 -----------------------------------------------------------
    "tlb.rv_cm06h":    ("lead.rv_cm06h", "tlb: miu_lead's req valid (the lead)"),
    "tlb.vpn_cm07h":   ("a2.vpn_cm07h", "tlb: miu_a2's leader VPN per slot"),
    "tlb.ms_cm07h":    ("a2.ms_cm07h", "tlb: miu_a2's L0 miss per slot"),
    "tlb.pl_cm06h":    ("pass.pv_cm02h", "tlb: miu_pass's pick (the lead)"),
    "tlb.pvpn_cm07h":  ("pass.vq_cm03h", "tlb: its VPN"),
    "tlb.fv_cm05h":    ("tp", "tlb: the TLB's fill, the walker's: not built"),
    "tlb.fvpn_cm06h":  ("tp", "tlb: walker fill"),
    "tlb.fppn_cm06h":  ("tp", "tlb: walker fill"),
    "tlb.ffold_cm06h": ("tp", "tlb: walker fill"),
    "tlb.fpm_cm06h":   ("tp", "tlb: walker fill"),
    "tlb.iv_cm06h":    ("0", "tlb: the invalidate, 'tied 0 until its channel lands'"),

    # ---- miu_a2 x1 ------------------------------------------------------------
    "a2.v_cm04h":    ("cap.v_cm04h", "a2: miu_cap's valids a cycle on"),
    "a2.rv_cm06h":   ("lead.rv_cm06h", "a2: miu_lead's flops: the req valid launched"),
    "a2.lsi_cm06h":  ("lead.lsi_cm06h", "a2: lead_set_index"),
    "a2.lq_cm06h":   ("lead.lq_cm06h", "a2: the leader's (address slot, quarter)"),
    "a2.la_cm06h":   ("lead.la_cm06h", "a2: the leader lane active"),
    "a2.fm_cm06h":   ("lead.fm_cm06h", "a2: {interleaved, local}"),
    "a2.fmb_cm06h":  ("lead.fmb_cm06h", "a2: miu_lead's copy"),
    "a2.fmc_cm06h":  ("lead.fmc_cm06h", "a2: miu_lead's copy"),
    "a2.l6_cm06h":   ("lead.l6_cm06h", "a2: miu_lead's l6"),
    "a2.rh_cm06h":   ("lead.rh_cm06h", "a2: R(ctx)'s VPN[31:6]"),
    "a2.cv_cm04h":   ("pass.cs_cm02h", "a2: candidate k stands at H-1 (miu_pass's cs, a slot's any-register valid)"),
    "a2.pv_cm06h":   ("lead.pv_cm06h", "a2: slot k launched a pass (miu_lead's flop)"),
    "a2.ppa_cm06h":  ("lead.pa_cm06h", "a2: its PA line"),
    "a2.ppf_cm06h":  ("lead.pf_cm06h", "a2: its pa_fold"),
    "a2.ppt_cm06h":  ("lead.pt_cm06h", "a2: its tag"),
    "a2.ppe_cm06h":  ("lead.pe_cm06h", "a2: its MQ entry"),
    "a2.ppr_cm06h":  ("lead.pr_cm06h", "a2: a re-ask"),
    "a2.ppi_cm06h":  ("lead.pi_cm06h", "a2: its id"),
    "a2.pid_cm06h":  ("ids.pid_cm06h", "a2: miu_ids's preselected id, req_id's other side (MA 704 (a))"),
    "a2.va_cm06h":   (_cat(["agu[%d].va_cm06h[0 +: 50]" % i for i in reversed(range(16))]),
                      "a2: each octet's lane 0 sum (miu_agu8's flops), [(s*NQ + q)*VW]"),
    "a2.c_cm06h":    ("form.c_cm06h", "a2: the local form's C (miu_form)"),
    "a2.lv_cm06h":   ("agu.va_cm06h", "a2: every lane's sum (miu_agu8's flops)"),
    "a2.am_cm06h":   (_cat(["agu[%d].ama_cm06h" % i for i in reversed(range(16))]),
                      "a2: every lane's active bit, miu_agu8's (* keep *) copy for miu_a2 (MA 704 (b))"),
    "a2.lc_cm06h":   (_cat(["agu[%d].lc_cm06h" % (4 * a + o) for a in reversed(range(NS)) for o in (2, 0)]),
                      "a2: lanes 0's and 16's lines again, {16, 0} (miu_agu8's keep copies) (INST: LC 1 on octets 0 and 2)"),
    "a2.fal_cm06h":  ("agu.fal_cm06h", "a2: F-ALIGN, active lanes only"),
    "a2.ilv_cm06h":  ("agu.ilv_cm06h", "a2: interleaved, each octet's copy"),
    "a2.ow_cm06h":   ("agu.ow_cm06h", "a2: an ordinary .global access, each octet's copy"),
    "a2.we_cm06h":   ("agu.we_cm06h", "a2: each lane's S[47:16+k] == W >> k"),
    "a2.l0v_cm11h":    ("tlb.l0v_cm11h", "a2: miu_tlb's L0 flops (the L0's refill loop, read at A2 from flops miu_tlb writes later)"),
    "a2.l0vpn_cm11h":  ("tlb.l0vpn_cm11h", "a2: miu_tlb's L0"),
    "a2.l0ppn_cm11h":  ("tlb.l0ppn_cm11h", "a2: miu_tlb's L0"),
    "a2.l0fold_cm11h": ("tlb.l0fold_cm11h", "a2: miu_tlb's L0"),
    "a2.l0pm_cm11h":   ("tlb.l0pm_cm11h", "a2: miu_tlb's L0"),

    # ---- miu_ids x1 -----------------------------------------------------------
    "ids.lv_cm05h":  ("tp", "ids: 'A1: slot k holds a lookup, which may take its id in A2 next cycle': ?? no A1 lookup-slot valid exists (miu_lead's are 06; pair.a1v_cm05h is per address slot; miu_pair's footprint flop own_q is H-1, tag 04, not H: unwired under MA 706 (b))"),
    "ids.tk_cm06h":  ("lead.it_cm06h", "ids: the take of slot k's preselected id (miu_lead's it)"),
    "ids.te_cm06h":  ("lead.pe_cm06h", "ids: the lookup's MQ entry ?? miu_lead's pe is a pass's entry only; a first pass's entry has no miu_lead output"),
    "ids.tp_cm06h":  ("lead.pv_cm06h", "ids: whether it is a record's pass ?? miu_lead's pv (any pass, the walker's included)"),
    "ids.tt_cm06h":  ("lead.pt_cm06h", "ids: its tag {record, L} (miu_pass's candidate tag via miu_lead)"),
    "ids.tm_cm06h":  ("tp", "ids: a pass's lanes, 'miu_rec's compares at the pick': ?? no output carries them to the take"),
    "ids.tl_cm06h":  ("tp", "ids: a pass's line VA[47:7]: ?? miu_lead carries the PA line (pa), not the VA line"),
    "ids.dp_cm06h":  ("a2.dr_cm07h", "ids: A2's drop (miu_a2's flops, a cycle on; numbered back from its effect)"),
    "ids.rs_cm04h":  ("tp", "ids: 'A response is captured': ?? one bit; miu_rcap's rv_cm12h is one a slot (an OR is logic in the parent)"),
    "ids.qv_cm05h":  ("rcap.cv_cm13h", "ids: rsp slot j's read (miu_rcap's capture, cv)"),
    "ids.qid_cm05h": ("tp", "ids: the response's req_id back, miu_rcap's rid_cm13h; a loop that closes only through DCU (id out at H+2 on the request, DCU's response at R1, rcap's flop at R1+1), which CCV-L23 cannot close inside ccv_miu: a test port until MA and IN rule how it is declared (MI-262)"),
    "ids.rl_cm06h":  ("tp", "ids: releases: the releaser (a response's id-read side) is not built"),
    "ids.rk_cm06h":  ("tp", "ids: re-ask keeps: the releaser is not built"),
    "ids.xg_cm06h":  ("pass.xg_cm02h", "ids: miu_pass picked it"),
    "ids.xc_cm06h":  ("a2.xc_cm07h", "ids: it launched past A2 (miu_a2)"),
    "ids.xd_cm06h":  ("a2.xd_cm07h", "ids: A2 dropped it (miu_a2)"),
    "ids.xm_cm06h":  ("pass.xm_cm03h", "ids: it missed the TLB (miu_pass)"),

    # ---- miu_mq x1 ------------------------------------------------------------
    "mq.mv_cm00h":  ("cats:" + M + "_valid", "mq: ccv_ooe_miu_memop, slot j's valid at M"),
    "mq.pay_cm01h": ("cats:" + M + "_payload", "mq: its payload at M + 1, slot j's at [j*PL] (the whole struct, 127 bits)"),
    "mq.fv_cm00h":  ("tp", "mq: free ports, 'entry fe[p] is done': ?? a first pass's completion frees it: rsp.dv_cm13h/me_cm13h, but dv also marks a pass's message (ps) and a withheld hit (out's wh)"),
    "mq.fe_cm00h":  ("tp", "mq: free port's entry: ?? rsp.me_cm13h (see fv)"),
    "mq.dn_cm00h":  ("snd.dn_cm02h", "mq: miu_snd e's done"),
    "mq.pk_cm00h":  ("pass.pk_cm02h", "mq: miu_pass: an entry picked"),
    "mq.pe_cm00h":  ("pass.pe_cm02h", "mq: which"),
    "mq.qe_cm00h":  ("pass.qe_cm02h", "mq: its TLB queue's entries"),
    "mq.qx_cm00h":  ("pass.qx_cm02h", "mq: re-ask flags"),
    "mq.qr_cm00h":  ("pass.qr_cm02h", "mq: head"),
    "mq.ni_cm00h":  ("pass.ni_cm02h", "mq: count"),
    "mq.cv_cm00h":  ("pass.cv_cm02h", "mq: miu_pass's candidate registers, all NC = 7 (MA 704 (c)): MA-54's free rule sees every register holding an entry"),
    "mq.cr_cm00h":  ("pass.cr_cm02h", "mq: the candidates' re-ask flags (MA 704 (c))"),
    "mq.ck_cm00h":  ("pass.ck_cm02h", "mq: the candidates' kinds (MA 704 (c))"),
    "mq.ce_cm00h":  ("pass.ce_cm02h", "mq: the candidates' MQ entries (MA 704 (c))"),
    "mq.tq_cm00h":  ("pass.tq_cm03h", "mq: a candidate taken (MA 704 (c))"),
    "mq.tx_cm00h":  ("pass.tx_cm03h", "mq: a TLB miss"),
    "mq.te_cm00h":  ("pass.te_cm03h", "mq: its entry"),
    "mq.tv_cm00h":  ("pass.tv_cm04h", "mq: and a cycle on"),
    "mq.tw_cm00h":  ("pass.te_cm04h", "mq: its entry a cycle on (te4)"),
    "mq.lv_cm00h":  ("lead.pv_cm06h", "mq: miu_lead: a launch (of a pass: the taker's flop)"),
    "mq.lr_cm00h":  ("lead.pr_cm06h", "mq: a re-ask"),
    "mq.le_cm00h":  ("lead.pe_cm06h", "mq: its entry"),
    "mq.dp_cm00h":  ("a2.pd_cm07h", "mq: miu_a2: a pass dropped"),
    "mq.de_cm00h":  ("a2.ppe_cm07h", "mq: its entry ('the stage before pde', read under pd)"),
    "mq.dv_cm00h":  ("a2.pdv_cm08h", "mq: and a cycle on"),
    "mq.dd_cm00h":  ("a2.pde_cm08h", "mq: its entry a cycle on"),
    "mq.rf_cm00h":  ("rec.fe_cm02h", "mq: miu_rec: entries with failed lanes standing"),
    "mq.av_cm04h":  ("cap.v_cm04h", "mq: miu_cap's valid a cycle on"),
    "mq.ae_cm05h":  ("pair.a1e_cm05h", "mq: the memop's entry (miu_pair's A1 flops)"),
    "mq.lo_cm06h":  (_agu_lanes(0, 7), "mq: each lane's sum S[6:0] (miu_agu8's flops)"),
    "mq.ilv_cm06h": ("agu.ilv_cm06h", "mq: interleaved, each octet's"),
    "mq.loc_cm06h": ("agu.loc_cm06h", "mq: local, each octet's"),
    "mq.cl_cm06h":  ("cats:form.c_cm06h[{s}*50 +: 7]", "mq: the local form's C[6:0] (miu_form's)"),

    # ---- miu_rec x1 (NG 1) ----------------------------------------------------
    "rec.rq_cm00h": ("tp", "rec: slot k's load spends one (the lead of its A2): " + NOLEAVE),
    "rec.rr_cm01h": ("rsp.rr_cm13h", "rec: one returned by a standing hit: miu_rsp's rr, dv and not ps per data slot, its own flop (MA 708); a loop, rsp's 13 read at rec's 01 (block 06)"),
    "rec.av_cm01h": ("tp", "rec: a load leaves the hit path: " + NOLEAVE),
    "rec.ae_cm01h": ("tp", "rec: its MQ entry: " + NOLEAVE),
    "rec.hi_cm01h": ("mq.hi_cm02h", "rec: miu_mq's echo, by entry (its flops)"),
    "rec.xa_cm01h": (_cat([x for e in reversed(range(NE))
                           for x in ("mq.a1_cm02h[%d +: 6]" % (e * 63 + 45), "mq.a1_cm02h[%d +: 3]" % (e * 63))]),
                     "rec: miu_mq's A1 bits by entry, {chwidth, pipes, xfer_size, xfer_signed} (A1 view [50:45], [2:0])"),
    # The failure ports, one a source (MA 705 (f)): each a whole net at one lag.
    "rec.fva_cm00h": ("a2.pd_cm07h", "rec: a pass dropped at A2: miu_a2's pd ('the requester's failure lead'), one a slot"),
    "rec.fta_cm01h": ("a2.pdt_cm08h", "rec: their tags a cycle on (miu_a2's pdt)"),
    "rec.fvp_cm00h": ("pass.tx_cm03h", "rec: a pick missed the TLB: miu_pass's tx ('tx leads miu_rec's failure port')"),
    "rec.ftp_cm01h": ("pass.tt_cm04h", "rec: its tag a cycle on (miu_pass's tt_cm04h)"),
    "rec.fvp1_cm00h": ("pass.tx1_cm03h", "rec: a pair's way 1 failed: miu_pass's tx1"),
    "rec.ftp1_cm01h": ("pass.tt1_cm04h", "rec: its tag a cycle on (miu_pass's tt1_cm04h)"),
    "rec.fr_cm01h": ("late.fr_cm04h", "rec: freed (its completion, miu_late's fr)"),

    # ---- miu_rec_rg x1 (GI 0, NG 1) -------------------------------------------
    "rg.rq_cm00h":  ("tp", "rg: slot k's load spends one: " + NOLEAVE),
    "rg.ps_cm00h":  ("rec.ps_cm00h", "rg: miu_rec's preselections, its keep copy for this group"),
    "rg.pv_cm00h":  ("rec.pv_cm00h", "rg: and their valids"),
    "rg.av_cm01h":  ("tp", "rg: slot k's load leaves the hit path: " + NOLEAVE),
    "rg.ae_cm01h":  ("tp", "rg: its MQ entry: " + NOLEAVE),
    "rg.am_cm01h":  (_cat(["agu[%d].amr_cm06h" % i for i in reversed(range(16))]),
                     "rg: its active lanes, miu_agu8's (* keep *) copy for miu_rec_rg (MA 704 (b))"),
    "rg.lo_cm01h":  (_agu_lanes(0, 7), "rg: its lanes' address [6:0]: miu_agu8's S[6:0] ?? unformed (miu_mq forms its lm from these with ilv/loc/C; the copy may want the formed bits)"),
    "rg.mv_cm01h":  ("snd.mv_cm02h", "rg: miu_snd's marks, a cycle ahead"),
    "rg.mt_cm02h":  ("snd.mt_cm02h", "rg: {record, L}"),
    "rg.ml_cm02h":  ("snd.ml_cm02h", "rg: its lanes"),
    "rg.mt1_cm02h": ("snd.mt1_cm02h", "rg: a pick's second line's tag"),
    "rg.ml1_cm02h": ("snd.ml1_cm02h", "rg: and lanes"),
    "rg.fva_cm00h":  ("a2.pd_cm07h", "rg: the failure ports, as miu_rec's: miu_a2's pd"),
    "rg.fta_cm01h":  ("a2.pdt_cm08h", "rg: their tags (miu_a2's pdt)"),
    "rg.fvp_cm00h":  ("pass.tx_cm03h", "rg: miu_pass's tx"),
    "rg.ftp_cm01h":  ("pass.tt_cm04h", "rg: its tag (tt_cm04h)"),
    "rg.fvp1_cm00h": ("pass.tx1_cm03h", "rg: miu_pass's tx1"),
    "rg.ftp1_cm01h": ("pass.tt1_cm04h", "rg: its tag (tt1_cm04h)"),
    "rg.bv_cm00h":  ("tp", "rg: back ports, a pass's data went (miu_rsp's): ?? no single flop: rsp.ps_cm13h is a guarded payload (valid only under dv)"),
    "rg.bt_cm01h":  ("rsp.pt_cm13h", "rg: its tag ?? rsp's pt is in bv's cycle, not a cycle on, and may reload then"),
    "rg.qv_cm00h":  ("hitq.qv_cm09h", "rg: miu_rec's query: 'qv at its 00' (miu_hitq's qv_cm09h)"),
    "rg.qt_cm01h":  ("hitq.qt_cm10h", "rg: the tag at 01 (miu_hitq's qt_cm10h)"),
    "rg.fr_cm01h":  ("late.fr_cm04h", "rg: this group's records freed (miu_late's completion)"),

    # ---- miu_snd x40 (i = MQ entry; ix_cm00h tied by the generator) -----------
    "snd.rq_cm00h": ("tp", "snd: slot k's load spends a reservation: " + NOLEAVE),
    "snd.re_cm00h": ("tp", "snd: its MQ entry: " + NOLEAVE),
    "snd.av_cm01h": ("tp", "snd: it leaves the hit path: " + NOLEAVE),
    "snd.am_cm01h": (_cat(["agu[%d].ams_cm06h[({i}//10)*8 +: 8]" % i for i in reversed(range(16))]),
                     "snd: its active lanes, miu_agu8's (* keep *) copies for miu_snd: copy g (ams [g*8 +: 8]) to entries g*10 .. g*10 + 9, fanout 10 (MA 704 (b), MA 706)"),
    "snd.vl_cm01h": (_agu_lanes(7, 41), "snd: its lanes' lines (miu_agu8's A2 flops), VA[47:7] of each sum"),
    "snd.ar_cm01h": ("rec.ar_cm01h", "snd: its target record (miu_rec's)"),
    "snd.pk_cm01h": ("pass.pk_cm02h", "snd: the pass picked"),
    "snd.pe_cm01h": ("pass.pe_cm02h", "snd: this entry, if it names ix"),
    "snd.fe_cm01h": ("rec.fe_cm02h", "snd: failures, from miu_rec, a cycle ahead (entry i's bit)"),
    "snd.fl_cm02h": ("rg.fl_cm03h", "snd: the lanes, from each record group (entry i's [i*NL +: NL], NG 1)"),
    "snd.fr_cm01h": ("late.fr_cm04h", "snd: miu_late's frees (the assert's only)"),
    "snd.fq_cm01h": ("mq.fq_cm01h", "snd: miu_mq's free list: this entry is free (entry i's bit)"),

    # ---- miu_hitq x1 ----------------------------------------------------------
    "hitq.v_cm04h":   ("cap.v_cm04h", "hitq: miu_cap's valids a cycle on"),
    "hitq.a1e_cm05h": ("pair.a1e_cm05h", "hitq: miu_pair's A1 flops: address slot s's MQ entry"),
    "hitq.rv_cm06h":  ("lead.rv_cm06h", "hitq: miu_lead's req valid"),
    "hitq.lq_cm06h":  ("lead.lq_cm06h", "hitq: miu_lead's leader one-hot"),
    "hitq.dr_cm07h":  ("a2.dr_cm07h", "hitq: miu_a2's drop"),
    "hitq.cv_cm04h":  ("pass.cs_cm02h", "hitq: miu_pass's flops at H-1: slot k's candidate valid (cs, 'miu_a2, miu_hitq: per slot')"),
    "hitq.pv_cm06h":  ("lead.pv_cm06h", "hitq: the pass taker's flops: a pass on slot k"),
    "hitq.pe_cm06h":  ("lead.pe_cm06h", "hitq: its entry"),
    "hitq.pt_cm06h":  ("lead.pt_cm06h", "hitq: its tag"),

    # ---- miu_rcap x4 (i = rsp slot) -------------------------------------------
    "rcap.v_cm11h":   ("top:dcu_miu_rsp_s{i}_valid", "rcap: dcu_miu_rsp_s<j>_valid, in R1-1"),
    "rcap.rid_cm12h": ("top:dcu_miu_rsp_s{i}_payload.req_id", "rcap: payload.req_id"),
    "rcap.rd_cm12h":  ("top:dcu_miu_rsp_s{i}_payload.read_data", "rcap: payload.read_data"),
    "rcap.hit_cm12h": ("top:dcu_miu_rsp_s{i}_payload.hit", "rcap: payload.hit"),
    "rcap.own_cm12h": ("top:dcu_miu_rsp_s{i}_payload.ownership_granted", "rcap: payload.ownership_granted"),
    "rcap.mlc_cm12h": ("top:dcu_miu_rsp_s{i}_payload.mlc_miss", "rcap: payload.mlc_miss"),
    "rcap.cb_cm12h":  ("top:dcu_miu_rsp_s{i}_payload.check_bits", "rcap: payload.check_bits"),

    # ---- miu_rsp x1 -----------------------------------------------------------
    "rsp.v_cm11h":  ("cats:top:dcu_miu_rsp_s{s}_valid", "rsp: dcu_miu_rsp_s<k>_valid, the no-flop end (11)"),
    "rsp.hv_cm12h": ("hitq.hv_cm12h", "rsp: miu_hitq's R1 flops"),
    "rsp.he_cm12h": ("hitq.he_cm12h", "rsp: entry"),
    "rsp.hd_cm12h": ("hitq.hd_cm12h", "rsp: entry one-hot"),
    "rsp.hr_cm12h": ("hitq.hr_cm12h", "rsp: a pass's record one-hot"),
    "rsp.hs_cm12h": ("hitq.hs_cm12h", "rsp: address slot"),
    "rsp.hp_cm12h": ("hitq.hp_cm12h", "rsp: pass bit"),
    "rsp.ht_cm12h": ("hitq.ht_cm12h", "rsp: tag"),
    "rsp.pm_cm12h": ("rg.qm_cm03h", "rsp: a pass's lane mask at R1 (MI-79): miu_rec's query lanes, raised from miu_hitq to land at 12 (miu_hitq header) ?? MA's source ruling (MI-79)"),
    "rsp.hi_cm02h": ("mq.hi_cm02h", "rsp: miu_mq's echo"),
    "rsp.a1_cm02h": ("mq.a1_cm02h", "rsp: miu_mq's A1 view"),
    "rsp.lm_cm07h": ("mq.lm_cm07h", "rsp: miu_mq's lane map"),
    "rsp.cp_cm07h": (CP, "rsp: miu_rec's copies by record, {cp, the group's cl} (rec_top.sv)"),

    # ---- miu_late x1 ----------------------------------------------------------
    "late.bv_cm00h": ("tp", "late: a pass's data went (miu_rsp's): ?? no single flop: rsp.ps_cm13h is guarded by dv"),
    "late.bt_cm01h": ("rsp.pt_cm13h", "late: its tag ?? rsp's pt is in bv's cycle, not a cycle on"),
    "late.bl_cm01h": ("tp", "late: its response's mlc_miss: ?? per data slot; miu_rcap's mlc_cm13h is per rsp slot"),
    "late.dn_cm04h": ("rg.dn_cm02h", "late: the records complete (the groups' dn, NG 1)"),
    "late.re_cm04h": ("rec.re_cm02h", "late: its MQ entry (miu_rec's)"),
    "late.hv_cm04h": ("hitq.hv_cm12h", "late: miu_hitq's R1"),
    "late.hp_cm04h": ("hitq.hp_cm12h", "late: a pass"),
    "late.hs_cm04h": ("hitq.hs_cm12h", "late: a first pass's address slot"),
    "late.cr_cm04h": ("out.cr_cm14h", "late: slot s's ccv_miu_ooe_cmpl credits (miu_out's cr)"),
    "late.cp_cm04h": (CP, "late: miu_rec's copies, by record (rec_top.sv's layout)"),

    # ---- miu_ext x16 (i = 4*data slot + octet) --------------------------------
    "ext.rv_cm12h": ("rcap.rv_cm12h", "ext: miu_rcap's R1 valids, every rsp slot's"),
    "ext.rd_cm13h": ("rcap.rd_cm13h", "ext: every rsp slot's read_data (miu_rcap)"),
    "ext.xs_cm13h": ("rsp.xs_cm13h[{i}*72 +: 72]", "ext: miu_rsp's R1 flops for slot s, the octet's lanes' selects"),
    "ext.dw_cm13h": ("rsp.dw_cm13h[{is}*2 +: 2]", "ext: the memop's chwidth"),
    "ext.xz_cm13h": ("rsp.xz_cm13h[{is}*3 +: 3]", "ext: {xfer_size, xfer_signed}"),

    # ---- miu_out x1 -----------------------------------------------------------
    "out.rv_cm12h": ("rcap.rv_cm12h", "out: miu_rcap's rsp valids at R1 (the lead)"),
    "out.rd_cm13h": ("rcap.rd_cm13h", "out: the captures at R2"),
    "out.cb_cm13h": ("rcap.cb_cm13h", "out: check_bits"),
    "out.dv_cm13h": ("rsp.dv_cm13h", "out: miu_rsp's R1 flops"),
    "out.ps_cm13h": ("rsp.ps_cm13h", "out: a pass's message"),
    "out.am_cm13h": ("rsp.am_cm13h", "out: active_mask"),
    "out.xs_cm13h": ("rsp.xs_cm13h", "out: lane selects"),
    "out.rt_cm13h": ("rsp.rt_cm13h", "out: rob_tag"),
    "out.dr_cm13h": ("rsp.dr_cm13h", "out: done_row"),
    "out.ri_cm13h": ("rsp.ri_cm13h", "out: rs_idx"),
    "out.ll_cm12h": ("late.dl_cm04h", "out: miu_late's lead (dl), 12 here"),
    "out.lv_cm13h": ("late.cv_cm04h", "out: miu_late's valid (cv), 13 here"),
    "out.lc_cm14h": ("late.cm_cm05h", "out: mlc_miss"),
    "out.lt_cm14h": ("late.rt_cm05h", "out: rob_tag"),
    "out.ld_cm14h": ("late.dr_cm05h", "out: done_row"),
    "out.li_cm14h": ("late.ri_cm05h", "out: rs_idx"),
    "out.lm_cm14h": ("late.lm_cm05h", "out: lane_mask"),
    "out.cg_cm14h": ("cats:top:miu_ooe_cmpl_s{s}_credit", "out: ccv_miu_ooe_cmpl_s<s>_credit, OOE's return pulse"),
}


def _dcu_req(k):
    """ccv_miu_dcu_req_t, first field most significant."""
    # req_id, pa_fold and drop, each with copies k1 (banks 0-3) and k2
    # (banks 4-7), from miu_a2's own (* keep *) registers at H+2 (MA 704 (a)):
    # copy j of slot k at [k*2 + j-1].
    rid = ["a2.rq_cm07h[%d +: 8]" % (k * 8)] + ["a2.rqk_cm07h[%d +: 8]" % ((k * 2 + j) * 8) for j in range(2)]
    drp = ["a2.dr_cm07h[%d]" % k] + ["a2.drk_cm07h[%d]" % (k * 2 + j) for j in range(2)]
    fold = ["a2.pf_cm07h[%d +: 3]" % (k * 3)] + ["a2.pfk_cm07h[%d +: 3]" % ((k * 2 + j) * 3) for j in range(2)]
    lsi = "lead.lsi_cm06h[%d +: 9]" % (k * 9)
    # The copies _k<j>: miu_lead's own (* keep *) flops (qvk, lsik; TI-948).
    lsik = ["lead.lsik_cm06h[%d +: 9]" % ((k * 8 + j) * 9) for j in range(8)]
    vk = ["lead.qvk_cm06h[%d]" % (k * 8 + j) for j in range(8)]
    return _cat(rid + ["a2.pa_cm07h[%d +: 48]" % (k * 48), "0:3", "0:4", "0:1",
                       "0:1024", "0:128", lsi] + lsik + drp + fold + ["0:1"] + vk)


def _cmpl(k):
    """ccv_miu_ooe_cmpl_t: rob_tag, done_row, rs_idx, status, cause,
    lane_mask, address, mlc_miss, more, lead_fault."""
    return _cat(["out.rt_cm15h[%d +: 8]" % (k * 8), "out.dr_cm15h[%d +: 2]" % (k * 2),
                 "out.ri_cm15h[%d +: 6]" % (k * 6), "0:2", "0:4", "out.lm_cm15h[%d +: 32]" % (k * 32),
                 "0:64", "out.mc_cm15h[%d]" % k, "0:1", "0:1"])


def _data(k):
    """ccv_miu_rcu_data_t: rob_tag, active_mask, pred_result, phys_dst,
    dst_pos, dst_width, phys_pred, pred_we, load_data."""
    return _cat(["rsp.rt_cm13h[%d +: 8]" % (k * 8), "rsp.am_cm13h[%d +: 32]" % (k * 32), "0:32",
                 "rsp.pd_cm13h[%d +: 8]" % (k * 8), "rsp.pp_cm13h[%d +: 2]" % (k * 2),
                 "rsp.dw_cm13h[%d +: 2]" % (k * 2), "rsp.pr_cm13h[%d +: 6]" % (k * 6), "0:1"] +
                ["ext[%d].ld_cm14h" % (4 * k + u) for u in reversed(range(4))])


# Not mapped (tied low by the generator): miu_ooe_cmpl_hint (miu_a2's nh_cm07h
# is the no_hit per address slot, but rs_idx, rob_tag, safe and the valid
# have no flop yet), the SPM, RAU, FET, CRU channels, kill_ack, and the
# credits of channels MIU receives at fixed latency.
OUT = {}
for _k in range(NS):
    OUT["miu_dcu_req_s%d_valid" % _k] = ("lead.qv_cm06h[%d]" % _k,
        "lead: slot k's req valid for DCU (qv: a first pass's or a pass's), H+1")
    OUT["miu_dcu_req_s%d_payload" % _k] = (_dcu_req(_k),
        "a2's flops at H+2 (PA, drop, pa_fold; drop and fold copies share a2's one flop ?? fanout copies), "
        "lead's lsi and its copies lsik, qvk (LEAD, H+1); "
        "req_id tied 0 ?? miu_ids' pid_cm06h is the preselected id at the take, a cycle before the payload, "
        "and a re-ask's is lead.pi_cm06h: miu_a2 to flop the id it launches; size, coh_op, exclusive_req, "
        "write_data, byte_mask and arm tied 0 (loads only) ?? size code for a line read")
    OUT["ooe_miu_memop_s%d_credit" % _k] = ("mq.cr_cm02h[%d]" % _k, "mq: ccv_ooe_miu_memop's credit return, a pulse a slot")
    OUT["miu_ooe_cmpl_s%d_valid" % _k] = ("out.cv_cm14h[%d]" % _k, "out: ccv_miu_ooe_cmpl's valid (14)")
    OUT["miu_ooe_cmpl_s%d_payload" % _k] = (_cmpl(_k),
        "out: the payload a cycle on (15); status, cause, address, more and lead_fault 0 ('come with their slices')")
    OUT["miu_rcu_data_s%d_valid" % _k] = ("rsp.dv_cm13h[%d]" % _k, "rsp: dv, the data valid on data slot a (launch R2, H+8)")
    OUT["miu_rcu_data_s%d_payload" % _k] = (_data(_k),
        "rsp's lead fields (13), ext's load_data (14); pred_result, pred_we 0 (rsp header) "
        "?? rob_tag is not LEAD: rsp's rt at 13 may reload at 14")
