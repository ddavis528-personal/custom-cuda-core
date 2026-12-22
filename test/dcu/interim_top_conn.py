"""interim_top_conn.py: ccv_dcu's connection table (DI-270), read by
test/dcu/gen-interim-top.py.

CONN maps each child input "inst.port" to (expr, note); OUT maps each block
output to (expr, note). Expressions (gen-interim-top.py, Gen.resolve):
  "inst.port"        counts decide: same count, same index; x1 sink from xN,
                     the concat; xN sink from x1, the i-th slice or a
                     broadcast; x8 from x4, the 4-slot concat. "inst[k].port"
                     names one instance. A slice may follow ("[8:3]",
                     "[{i}*8 +: 8]") on a x1 source or a same-count source.
  "top:<verilog>"    a block input expression ({i}: the sink's index)
  "cats:<tpl>"       concat over s = 3..0; "catb:<tpl>" over b = 7..0
  "cat:[e1, e2]"     concat, MSB first
  "tp"               a test port (no child drives it yet)
  "0"                tie low
Notes cite the child's header (rtl/dcu/dcu_<name>.sv); "??" marks a guess.
"""

# FRAME: a child's stage offset in ccv_dcu's frame, where its own numbering
# starts elsewhere (MA 631: fix misnumbering by retagging, declare only real
# loops). A cycle's summed deficit does not move under any offset, so each
# entry only moves a deficit onto its loop's true back edge or, with no loop
# behind it, clears it:
#   wake +4:  dcu_wake numbers from its earliest wake input, prb's pr at 05;
#             its outputs leave the block, so u_wake.pr was no loop at all.
#   pf_bq +4: pf_bq reads pf_seq's cl/cla/cbk at 16/17; the prefetch loop's
#             whole deficit then sits on its issue into bctl (phla/phv).
#   rslot +4: rslot reads bstm's bmd at 10; nothing of rslot's reaches a
#             bstm, so u_rslot*.mq was no loop either.
FRAME = {"wake": 4, "pf_bq": 4, "rslot": 4}

P = "top:miu_dcu_req_s{s}_payload"
CH = "ccv_miu_dcu_req: valid at H+1 (cc01h), payload on the wire at H+2 (cc02h)"

CONN = {
    # ---- dcu_cap x4 (i = MIU slot) ----------------------------------------
    "cap.rv_cc01h":   ("top:miu_dcu_req_s{i}_valid", "cap: the slot's valid (LEAD); " + CH),
    "cap.lsi_cc01h":  ("top:miu_dcu_req_s{i}_payload.lead_set_index", "cap: lead_set_index, LEAD, with the valid"),
    "cap.rid_cc02h":  ("top:miu_dcu_req_s{i}_payload.req_id", "cap: payload at arrival 0"),
    "cap.pa_cc02h":   ("top:miu_dcu_req_s{i}_payload.phys_addr[47:7]", "cap: the line, PA[47:7]"),
    "cap.fold_cc02h": ("top:miu_dcu_req_s{i}_payload.pa_fold", "cap: pa_fold; the struct carries it (TI-518), so the header's own-fold tie no longer applies"),
    "cap.drop_cc02h": ("top:miu_dcu_req_s{i}_payload.drop", "cap: payload drop"),
    "cap.coh_cc02h":  ("top:miu_dcu_req_s{i}_payload.coh_op", "cap: payload coh_op"),
    "cap.excl_cc02h": ("top:miu_dcu_req_s{i}_payload.exclusive_req", "cap: payload exclusive_req"),

    # ---- dcu_rslot x4 (i = slot) ------------------------------------------
    "rslot.sl_cc05h":   ("rarb.sl_cc06h", "rslot: dcu_rarb D3, this slot may carry an answer (bit i)"),
    "rslot.sv_cc06h":   ("rarb.sv_cc06h", "rslot: dcu_rarb D4 slot valid (bit i)"),
    "rslot.ssel_cc06h": ("cat:[tp:8, rarb.ssel_cc06h[{i}*12 +: 12]]",
                         "rslot: one-hot banks, fill buffers, then banks' dcu_bstm; rarb gives 12 a slot (banks, buffers); the bstm 8 have no source yet: tp"),
    "rslot.srid_cc06h": ("rarb.srid_cc06h", "rslot: the answer's lead_req_id, rarb's [i*8 +: 8]"),
    "rslot.sak_cc06h":  ("rarb.sak_cc06h", "rslot: rarb's store ack (bit i)"),
    "rslot.bq_cc06h":   ("bdat.dq_cc07h", "rslot: every bank's dcu_bdat flop behind the macro (D4), concat"),
    "rslot.fdata_cc06h": ("fill.bdata_cc05h", "rslot: dcu_fill's buffers' data"),
    "rslot.fchk_cc06h": ("fill.bchk_cc05h", "rslot: dcu_fill's buffers' check bits"),
    "rslot.fmiss_cc06h": ("fill.bmiss_cc05h", "rslot: dcu_fill's buffers' mlc_miss"),
    "rslot.mq_cc06h":   ("bstm.bmd_cc10h", "rslot: every bank's dcu_bstm merged line, concat"),

    # ---- dcu_rarb x1 ------------------------------------------------------
    "rarb.avl_cc05h":   ("bctl.avl_cc04h", "rarb: each bank's dcu_bctl D3 answer fields"),
    "rarb.aown_cc05h":  ("bctl.aown_cc04h", "rarb: bctl answer"),
    "rarb.aoslot_cc05h": ("bctl.aoslot_cc04h", "rarb: bctl answer"),
    "rarb.av_cc05h":    ("bctl.av_cc04h", "rarb: bctl D3 av (to dcu_rarb)"),
    "rarb.arid_cc05h":  ("bctl.arid_cc04h", "rarb: bctl answer"),
    "rarb.aslot_cc05h": ("bctl.aslot_cc04h", "rarb: bctl answer"),
    "rarb.alate_cc05h": ("bctl.alate_cc04h", "rarb: bctl answer"),
    "rarb.aage_cc05h":  ("bctl.aage_cc04h", "rarb: bctl answer"),
    "rarb.kl_cc05h":    ("bctl.sal_cc04h", "rarb: each bank's store ack lane (bctl sal/sav/srid/sslot)"),
    "rarb.kv_cc05h":    ("bctl.sav_cc04h", "rarb: store ack valid"),
    "rarb.krid_cc05h":  ("bctl.srid_cc04h", "rarb: store ack req_id"),
    "rarb.kslot_cc05h": ("bctl.sslot_cc04h", "rarb: store ack slot"),
    "rarb.bnl_cc05h":   ("fill.bnl_cc06h", "rarb: dcu_fill's buffers' next list"),
    "rarb.fcnt_cc05h":  ("mshr.fcnt_cc05h", "rarb: the banks' merge counts, the same wires as dcu_fill's fcnt"),
    "rarb.blist_cc05h": ("fill.blist_cc05h", "rarb: dcu_fill's buffers' lists"),
    "rarb.fpend_cc05h": ("fill.fpend_cc04h", "rarb: dcu_fill's pending"),
    "rarb.crt_cc05h":   ("cats:top:dcu_miu_rsp_s{s}_credit", "rarb: ccv_dcu_miu_rsp's credit, a bit a slot"),
    "rarb.rv_cc05h":    ("cats:top:miu_dcu_req_s{s}_valid", "rarb: the request channel's valid, a bit a slot"),
    "rarb.want_cc05h":  ("park.want_cc09h", "rarb: each bank's dcu_park want"),
    "rarb.old_cc05h":   ("park.old_cc09h", "rarb: dcu_park old"),
    "rarb.bkw_cc05h":   ("bctl.bkw_cc04h", "rarb: bctl bkw"),
    "rarb.fhq_cc05h":   ("bctl.fhq_cc04h", "rarb: bctl fhq"),

    # ---- dcu_bctl x8 (i = bank) -------------------------------------------
    "bctl.rv_cc01h":   ("cats:" + P + ".valid_k{k}", "bctl: every slot's valid, raw (bank match on lsb) (its copy _k<i+1>, fanout_copies)"),
    "bctl.lsb_cc01h":  ("cats:" + P + ".lead_set_index_k{k}[2:0]", "bctl: lsb_cc01h[s*NB +: NB] == bank_cr00h, the lsi's bank bits (its copy _k<i+1>, fanout_copies)"),
    "bctl.lsi_cc02h":  ("cap.lsi_cc02h", "bctl: every slot's lsi from dcu_cap"),
    "bctl.rid_cc02h":  ("cats:" + P + ".req_id_k{h}", "bctl: payload wires at arrival 0 (DI-26) (copy _k1 for banks 0-3, _k2 for 4-7, fanout_copies)"),
    "bctl.fold_cc02h": ("cats:" + P + ".pa_fold_k{h}", "bctl: payload pa_fold at arrival 0 (copy _k1 for banks 0-3, _k2 for 4-7, fanout_copies)"),
    "bctl.drop_cc02h": ("cats:" + P + ".drop_k{h}", "bctl: payload drop at arrival 0 (copy _k1 for banks 0-3, _k2 for 4-7, fanout_copies)"),
    "bctl.pa_cc03h":   ("cap.pa_cc03h", "bctl: dcu_cap's held payload"),
    "bctl.fold_cc03h": ("cap.fold_cc03h", "bctl: dcu_cap"),
    "bctl.coh_cc03h":  ("cap.coh_cc03h", "bctl: dcu_cap"),
    "bctl.excl_cc03h": ("cap.excl_cc03h", "bctl: dcu_cap"),
    "bctl.hit_cc04h":  ("btag.hit_cc04h", "bctl: the bank's dcu_btag hit"),
    "bctl.way_cc04h":  ("btag.way_cc04h", "bctl: dcu_btag way, one hot"),
    "bctl.fxv_cc03h":  ("fix.fxv_cc05h", "bctl: dcu_fix's rewrite valid for this bank (bit i)"),
    "bctl.fxw_cc04h":  ("fix.fxw_cc05h", "bctl: dcu_fix rewrite, broadcast"),
    "bctl.fxa_cc04h":  ("fix.fxa_cc05h", "bctl: dcu_fix row, broadcast"),
    "bctl.fxd_cc04h":  ("fix.fxd_cc10h", "bctl: dcu_fix corrected line, broadcast"),
    "bctl.fwe_cc00h":  ("tp", "bctl: tag-write port; no child drives it yet"),
    "bctl.fws_cc01h":  ("tp", "bctl: no child drives it yet"),
    "bctl.fwy_cc01h":  ("tp", "bctl: no child drives it yet"),
    "bctl.fwf_cc01h":  ("tp", "bctl: no child drives it yet"),
    "bctl.flv_cc03h":  ("mshr.flv_cc05h", "bctl: the bank's dcu_mshr fill lead"),
    "bctl.fbk_cc03h":  ("mshr.fbk_cc05h", "bctl: dcu_mshr fill bank one-hot"),
    "bctl.fls_cc03h":  ("mshr.fpa_cc05h[8:3]", "bctl: the fill's set in bank = line[8:3] = PA[15:10] of dcu_mshr's fpa"),
    "bctl.fwset_cc03h": ("mshr.fwpa_cc06h[8:3]", "bctl: the fill write's set in bank, line[8:3] of dcu_mshr's fwpa"),
    "bctl.fwfold_cc03h": ("mshr.fwfold_cc06h", "bctl: dcu_mshr fill fold"),
    "bctl.fwb_cc03h":  ("fill.wb_cc06h", "bctl: dcu_fill's write request (DI-39), broadcast"),
    "bctl.fbd_cc04h":  ("fill.bdata_cc05h", "bctl: dcu_fill's buffers' data"),
    "bctl.fbc_cc04h":  ("fill.bchk_cc05h", "bctl: dcu_fill's buffers' check bits"),
    "bctl.fwpf_cc03h": ("mshr.fwpf_cc06h", "bctl: dcu_mshr fill is a prefetch's"),
    "bctl.fwent_cc03h": ("mshr.fwent_cc06h", "bctl: dcu_mshr fill entry"),
    "bctl.ov_cc04h":   ("mshr.ov_cc05h", "bctl: dcu_mshr outcome"),
    "bctl.owait_cc04h": ("mshr.owait_cc05h", "bctl: dcu_mshr outcome"),
    "bctl.owhy_cc04h": ("mshr.owhy_cc05h", "bctl: dcu_mshr outcome"),
    "bctl.rgv_cc04h":  ("fill.rgv_cc03h", "bctl: dcu_fill retry grant, broadcast"),
    "bctl.rgb_cc04h":  ("fill.rgb_cc03h", "bctl: dcu_fill retry bank, broadcast"),
    "bctl.sti_cc03h":  ("bstd.ix_cc04h", "bctl: the bank's dcu_bstd entry index"),
    "bctl.bk0_cc04h":  ("bord.bk0_cc06h", "bctl: the bank's dcu_bord store pick"),
    "bctl.bk1_cc04h":  ("bord.bk1_cc06h", "bctl: dcu_bord"),
    "bctl.bkl_cc04h":  ("bord.bkl_cc06h", "bctl: dcu_bord"),
    "bctl.bks_cc04h":  ("bord.bks_cc06h", "bctl: dcu_bord"),
    "bctl.bh_cc04h":   ("bord.bh_cc06h", "bctl: dcu_bord"),
    "bctl.bw_cc04h":   ("bord.bw_cc06h", "bctl: dcu_bord"),
    "bctl.bwa_cc04h":  ("bord.bwa_cc06h", "bctl: dcu_bord"),
    "bctl.bmd_cc04h":  ("bstm.bmd_cc10h", "bctl: the bank's dcu_bstm merged line"),
    "bctl.mue_cc04h":  ("bstm.mue_cc09h", "bctl: dcu_bstm merge UE"),
    "bctl.pcap_cc04h": ("park.cap_cc09h", "bctl: the bank's dcu_park"),
    "bctl.pold_cc04h": ("park.old_cc09h", "bctl: dcu_park"),
    "bctl.bha_cc04h":  ("bord.bha_cc06h", "bctl: dcu_bord"),
    "bctl.wpin_cc04h": ("park.wpin_cc09h", "bctl: dcu_park"),
    "bctl.spin_cc04h": ("park.spin_cc09h", "bctl: dcu_park"),
    "bctl.pkw_cc04h":  ("park.want_cc09h", "bctl: dcu_park want"),
    "bctl.pkg_cc04h":  ("rarb.go_cc06h", "bctl: dcu_rarb go for this bank (bit i)"),
    "bctl.pks_cc04h":  ("rarb.gslot_cc06h", "bctl: dcu_rarb go slot, [i*2 +: 2]"),
    "bctl.pkr_set_cc04h": ("park.rq_set_cc09h", "bctl: dcu_park re-read"),
    "bctl.pkr_way_cc04h": ("park.rq_way_cc09h", "bctl: dcu_park re-read"),
    "bctl.pkr_rid_cc04h": ("park.rq_rid_cc09h", "bctl: dcu_park re-read"),
    "bctl.vpin_cc04h": ("park.vpin_cc09h", "bctl: dcu_park"),
    "bctl.phv_cc04h":  ("pf_bq.hv_cc14h", "bctl: dcu_pf_bq's head for this bank (bit i)"),
    "bctl.phla_cc04h": ("pf_bq.hla_cc14h", "bctl: dcu_pf_bq head line, [i*41 +: 41]"),
    "bctl.ilru_cc04h": ("pfcfg.ilru_cc04h", "bctl: dcu_pfcfg's flop, broadcast"),
    "bctl.wbpa_cc04h": ("wb.wkpa_cc06h[{i}//4*82 +: 82]", "wb: keep-copied lines, copy c for banks 4c to 4c+3 (DI-245)"),
    "bctl.wblv_cc04h": ("wb.wklv_cc06h[{i}//4*2 +: 2]", "wb: their live bits, copy c for banks 4c to 4c+3"),
    "bctl.vdr_cc04h":  ("bord.dr_cc06h", "bctl: dcu_bord dirty"),
    "bctl.wof_cc04h":  ("wb.wof_cc05h", "wb: the offer to bank i (bit i)"),

    # ---- dcu_btag x8 ------------------------------------------------------
    "btag.rv_cc01h":  ("cats:" + P + ".valid_k{k}", "btag: every slot's valid (its copy _k<i+1>, fanout_copies)"),
    "btag.lsb_cc01h": ("cats:" + P + ".lead_set_index_k{k}[2:0]", "btag: every slot's bank bits (its copy _k<i+1>, fanout_copies)"),
    "btag.lsi_cc02h": ("cap.lsi_cc02h", "btag: dcu_cap's lsi"),
    "btag.pa_cc03h":  ("cap.pa_cc03h", "btag: dcu_cap's line"),
    "btag.xv_cc01h":  ("bctl.xv_cc04h", "btag: the bank's dcu_bctl state change"),
    "btag.xs_cc02h":  ("bctl.xs_cc04h", "btag: dcu_bctl"),
    "btag.xl_cc03h":  ("bctl.xl_cc04h", "btag: dcu_bctl"),
    "btag.mc_cc01h":  ("bctl.mc_cc04h", "btag: dcu_bctl"),
    "btag.mw_cc02h":  ("bctl.mw_cc04h", "btag: dcu_bctl"),
    "btag.ms_cc02h":  ("bctl.ms_cc04h", "btag: dcu_bctl"),
    "btag.mwy_cc02h": ("bctl.mwy_cc04h", "btag: dcu_bctl"),
    "btag.me_cc03h":  ("tp", "btag: fill's tag entry; no child outputs it yet"),
    "btag.mpf_cc03h": ("tp", "btag: mshr fwpf is at F+2, not W+1, and bctl carries no copy"),
    "btag.twe_cc02h": ("tp", "btag: test write port"),
    "btag.twa_cc03h": ("tp", "btag: test write port"),
    "btag.twd_cc03h": ("tp", "btag: test write port"),
    "btag.pu_cc04h":  ("bctl.pu_cc04h", "btag: dcu_bctl"),

    # ---- dcu_bdat x8 ------------------------------------------------------
    "bdat.rd_cc04h":    ("bctl.rd_cc04h", "bdat: the bank's dcu_bctl read"),
    "bdat.fxr_cc04h":   ("bctl.fxg_cc04h", "bdat: dcu_bctl's fix grant"),
    "bdat.evr_cc04h":   ("bctl.evr_cc04h", "bdat: dcu_bctl's EvictR"),
    "bdat.row_cc05h":   ("bctl.rrow_cc05h", "bdat: dcu_bctl's row"),
    "bdat.rdata_cc06h": ("bctl.rdata_cc06h", "bdat: dcu_bctl's macro read data"),

    # ---- dcu_bord x8 ------------------------------------------------------
    "bord.sg_cc04h":  ("bctl.sg_cc04h", "bord: dcu_bctl store grant"),
    "bord.sa_cc05h":  ("bctl.sga_cc04h", "bord: dcu_bctl {set,way}"),
    "bord.si_cc05h":  ("bctl.sgi_cc04h", "bord: dcu_bctl entry"),
    "bord.fw_cc04h":  ("bctl.wdv_cc04h", "bord: the fill's write W (bctl wdv)"),
    "bord.fa_cc05h":  ("tp", "bord: bctl outputs no fill {set,way} a cycle on"),
    "bord.fd_cc05h":  ("tp", "bord: bctl outputs no fill dirty"),
    "bord.rv_cc04h":  ("bctl.rvp_cc04h", "bord: dcu_bctl"),
    "bord.flv_cc04h": ("mshr.flv_cc05h", "bord: dcu_mshr fill lead"),
    "bord.fbk_cc04h": ("mshr.fbk_cc05h", "bord: dcu_mshr fill bank"),
    "bord.rs_cc05h":  ("bctl.rvs_cc04h", "bord: dcu_bctl"),

    # ---- dcu_bstd x8 ------------------------------------------------------
    "bstd.rv_cc01h":  ("cats:" + P + ".valid_k{k}", "bstd: every slot's valid (its copy _k<i+1>, fanout_copies)"),
    "bstd.lsb_cc01h": ("cats:" + P + ".lead_set_index_k{k}[2:0]", "bstd: lead_set_index's bank bits (its copy _k<i+1>, fanout_copies)"),
    "bstd.coh_cc03h": ("cap.coh_cc03h", "bstd: the payload's coh_op, held by dcu_cap"),
    "bstd.drop_cc03h": ("cap.drop_cc03h", "bstd: drop, held by dcu_cap"),
    "bstd.wd_cc03h":  ("tp", "bstd: write_data at H+3 with coh; the channel carries it at H+2 and dcu_cap holds no copy yet: tp until one of them carries it"),
    "bstd.bm_cc03h":  ("tp", "bstd: byte_mask, at H+3 as wd: tp"),
    "bstd.re_cc04h":  ("bord.re_cc06h", "bstd: dcu_bord read"),
    "bstd.ra_cc04h":  ("bord.ra_cc06h", "bstd: dcu_bord read entry"),
    "bstd.fe_cc04h":  ("bord.fe_cc06h", "bstd: dcu_bord free"),
    "bstd.fi_cc04h":  ("bord.fi_cc06h", "bstd: dcu_bord free entry"),

    # ---- dcu_bstm x8 ------------------------------------------------------
    "bstm.mg_cc04h": ("tp", "bstm: merge grant; bctl outputs none"),
    "bstm.cr_cc04h": ("tp", "bstm: bctl outputs none"),
    "bstm.dq_cc07h": ("bdat.dq_cc07h", "bstm: the bank's dcu_bdat flop"),
    "bstm.rc_cc08h": ("bdat.rc_cc08h", "bstm: dcu_bdat recomputed check bits"),
    "bstm.rd_cc08h": ("bstd.rd_cc06h", "bstm: dcu_bstd store data"),
    "bstm.rm_cc08h": ("bstd.rm_cc06h", "bstm: dcu_bstd store mask"),

    # ---- dcu_mshr x8 ------------------------------------------------------
    "mshr.v_cc02h":    ("cap.v_cc02h", "mshr: every slot's dcu_cap valid"),
    "mshr.lsi_cc02h":  ("cap.lsi_cc02h", "mshr: dcu_cap"),
    "mshr.rid_cc03h":  ("cap.rid_cc03h", "mshr: dcu_cap"),
    "mshr.pa_cc03h":   ("cap.pa_cc03h", "mshr: dcu_cap"),
    "mshr.fold_cc03h": ("cap.fold_cc03h", "mshr: dcu_cap"),
    "mshr.coh_cc03h":  ("cap.coh_cc03h", "mshr: dcu_cap"),
    "mshr.excl_cc03h": ("cap.excl_cc03h", "mshr: dcu_cap"),
    "mshr.drop_cc03h": ("cap.drop_cc03h", "mshr: dcu_cap"),
    "mshr.dv_cc04h":   ("bctl.dv_cc04h", "mshr: the bank's dcu_bctl decision"),
    "mshr.hit_cc04h":  ("btag.hit_cc04h", "mshr: dcu_btag hit"),
    "mshr.mslot_cc04h": ("bctl.mslot_cc04h", "mshr: dcu_bctl slot"),
    "mshr.rgv_cc03h":  ("fill.rgv_cc03h", "mshr: dcu_fill retry grant"),
    "mshr.rgb_cc03h":  ("fill.rgb_cc03h", "mshr: dcu_fill retry bank"),
    "mshr.rpa_cc04h":  ("fill.rpa_cc04h", "mshr: dcu_fill retry payload, broadcast"),
    "mshr.rrid_cc04h": ("fill.rrid_cc04h", "mshr: dcu_fill"),
    "mshr.rop_cc04h":  ("fill.rop_cc04h", "mshr: dcu_fill"),
    "mshr.rexcl_cc04h": ("fill.rexcl_cc04h", "mshr: dcu_fill"),
    "mshr.rfold_cc04h": ("fill.rfold_cc04h", "mshr: dcu_fill"),
    "mshr.rsti_cc04h": ("fill.rsti_cc04h", "mshr: dcu_fill"),
    "mshr.kl_cc03h":   ("bctl.kl_cc04h", "mshr: dcu_bctl prefetch check lead"),
    "mshr.kpa_cc04h":  ("bctl.kpa_cc04h", "mshr: dcu_bctl"),
    "mshr.khd_cc04h":  ("bctl.khd_cc04h", "mshr: dcu_bctl"),
    "mshr.rsv_cc04h":  ("pfcfg.rsv_cc04h", "mshr: dcu_pfcfg reserve"),
    "mshr.ifl_cc04h":  ("pfcfg.infl_cc04h", "mshr: dcu_pfcfg in-flight limit"),
    "mshr.prom_cc04h": ("pfcfg.prom_cc04h", "mshr: dcu_pfcfg promote"),
    "mshr.snv_cc05h":  ("fill.mv_cc05h", "mshr: dcu_fill's send, sbk under mv"),
    "mshr.sbk_cc05h":  ("fill.sbk_cc05h", "mshr: dcu_fill bank sent from"),
    "mshr.fv_cc03h":   ("top:mlc_dcu_rsp_payload.valid_k{h}", "mshr: ccv_mlc_dcu_rsp from the channel port, not through fill (copy _k1 for mshr 0-3, _k2 for 4-7, fanout_copies)"),
    "mshr.frid_cc04h": ("top:mlc_dcu_rsp_payload.req_id_k{h}", "mshr: the response's req_id (copy _k1 for mshr 0-3, _k2 for 4-7, fanout_copies)"),
    "mshr.xv_cc04h":   ("fill.xv_cc06h", "mshr: dcu_fill's free of an entry"),
    "mshr.xid_cc04h":  ("fill.xid_cc06h", "mshr: dcu_fill entry"),

    # ---- dcu_park x8 ------------------------------------------------------
    "park.av_cc05h":      ("bctl.pav_cc04h", "bctl: pav, 'av for dcu_park: every answer but the park's own'"),
    "park.ds_set_cc06h":  ("bctl.ds_set_cc06h", "park: dcu_bctl D3 answer {set,way,...}"),
    "park.ds_way_cc06h":  ("bctl.ds_way_cc06h", "park: dcu_bctl"),
    "park.ds_rid_cc06h":  ("bctl.ds_rid_cc04h", "park: dcu_bctl (stage tags module-local)"),
    "park.ds_hit_cc06h":  ("bctl.ds_hit_cc04h", "park: dcu_bctl"),
    "park.ds_og_cc06h":   ("bctl.ds_og_cc04h", "park: dcu_bctl"),
    "park.ds_miss_cc06h": ("bctl.ds_miss_cc04h", "park: dcu_bctl"),
    "park.lost_cc06h":    ("rarb.lost_cc06h", "park: dcu_rarb lost for bank i (bit i)"),
    "park.ce_cc08h":      ("bdat.ce2_cc09h", "bdat: ce2 is dcu_park's CE entry (DI-153)"),
    "park.go_cc08h":      ("rarb.go_cc06h", "park: dcu_rarb go (bit i)"),
    "park.vck_set_cc08h": ("bctl.vck_set_cc04h", "park: dcu_bctl"),
    "park.flv_cc07h":     ("mshr.flv_cc05h", "park: dcu_mshr fill lead"),
    "park.fls_cc07h":     ("mshr.fpa_cc05h[8:3]", "park: the fill's set in bank, line[8:3]"),
    "park.wck_set_cc08h": ("bctl.wck_set_cc04h", "park: dcu_bctl"),
    "park.wck_way_cc08h": ("bctl.wck_way_cc04h", "park: dcu_bctl"),
    "park.sck_set_cc08h": ("bctl.sck_set_cc04h", "park: dcu_bctl"),

    # ---- dcu_fill x1 ------------------------------------------------------
    "fill.fv_cc03h":    ("top:mlc_dcu_rsp_valid", "fill: ccv_mlc_dcu_rsp valid (LEAD)"),
    "fill.frid_cc04h":  ("top:mlc_dcu_rsp_payload.req_id", "fill: payload at arrival 0"),
    "fill.fdata_cc04h": ("top:mlc_dcu_rsp_payload.line_data", "fill: payload"),
    "fill.fown_cc04h":  ("top:mlc_dcu_rsp_payload.ownership", "fill: payload"),
    "fill.fmiss_cc04h": ("top:mlc_dcu_rsp_payload.miss", "fill: payload"),
    "fill.fcnt_cc05h":  ("mshr.fcnt_cc05h", "fill: every bank's dcu_mshr merge count"),
    "fill.flist_cc05h": ("mshr.flist_cc05h", "fill: dcu_mshr merge lists"),
    "fill.wdv_cc05h":   ("bctl.wdv_cc04h", "fill: every bank's dcu_bctl write done"),
    "fill.wdb_cc05h":   ("bctl.wdb_cc04h", "fill: dcu_bctl write buffer"),
    "fill.atk_cc05h":   ("rarb.atk_cc06h", "fill: dcu_rarb's answers taken"),
    "fill.rov_cc02h":   ("bctl.rov_cc04h", "fill: every bank's dcu_bctl retry offer"),
    "fill.rstp_cc02h":  ("bctl.rstp_cc04h", "fill: dcu_bctl"),
    "fill.rpa_cc03h":   ("bctl.rpa_cc04h", "fill: dcu_bctl"),
    "fill.rrid_cc03h":  ("bctl.rrid_cc04h", "fill: dcu_bctl"),
    "fill.rop_cc03h":   ("bctl.rop_cc04h", "fill: dcu_bctl"),
    "fill.rexcl_cc03h": ("bctl.rexcl_cc04h", "fill: dcu_bctl"),
    "fill.rfold_cc03h": ("bctl.rfold_cc04h", "fill: dcu_bctl"),
    "fill.rsti_cc03h":  ("bctl.rsti_cc04h", "fill: dcu_bctl"),
    "fill.hv_cc05h":    ("mshr.hv_cc05h", "fill: every bank's dcu_mshr request head"),
    "fill.hstp_cc05h":  ("mshr.hstp_cc05h", "fill: dcu_mshr"),
    "fill.hpf_cc05h":   ("mshr.hpf_cc05h", "fill: dcu_mshr head is a prefetch's"),
    "fill.pid_cc05h":   ("mshr.pid_cc05h", "fill: dcu_mshr"),
    "fill.ppa_cc05h":   ("mshr.ppa_cc05h", "fill: dcu_mshr"),
    "fill.pcoh_cc05h":  ("mshr.pcoh_cc05h", "fill: dcu_mshr"),
    "fill.mcr_cc04h":   ("top:dcu_mlc_req_credit", "fill: ccv_dcu_mlc_req's credit"),

    # ---- dcu_fix x1 -------------------------------------------------------
    "fix.ce_cc02h":  ("bdat.ce2_cc09h", "fix: each bank's dcu_bdat 'a read found a CE and no UE' (ce2)"),
    "fix.row_cc03h": ("bdat.ev_row_cc10h", "fix: 'the read's row a cycle on' (bdat D7 ev_row)"),
    "fix.fxg_cc04h": ("bctl.fxg_cc04h", "fix: every bank's dcu_bctl fix grant"),
    "fix.we_cc04h":  ("bctl.we_cc04h", "fix: dcu_bctl write enable"),
    "fix.sa_cc04h":  ("bctl.sa_cc04h", "fix: dcu_bctl SRAM address"),
    "fix.dq_cc07h":  ("bdat.dq_cc07h", "fix: every bank's dcu_bdat flop"),
    "fix.rc_cc08h":  ("bdat.rc_cc08h", "fix: dcu_bdat recomputed check bits"),

    # ---- dcu_wb x1 --------------------------------------------------------
    "wb.ewt_cc03h":  ("bctl.ewt_cc04h", "wb: each bank's dcu_bctl victim read waiting"),
    "wb.vr_cc04h":   ("bctl.vr_cc04h", "wb: dcu_bctl victim read access G"),
    "wb.vent_cc05h": ("bctl.vent_cc04h", "wb: dcu_bctl victim's entry"),
    "wb.vtv_cc04h":  ("btag.vtv_cc04h", "wb: each bank's dcu_btag victim pulse (DI-256 (4))"),
    "wb.vtl_cc04h":  ("btag.vtl_cc04h", "wb: dcu_btag victim valid"),
    "wb.vtp_cc05h":  ("btag.vtp_cc04h", "wb: dcu_btag victim line"),
    "wb.dq_cc07h":   ("bdat.dq_cc07h", "wb: each bank's dcu_bdat flop"),
    "wb.rc_cc08h":   ("bdat.rc_cc08h", "wb: dcu_bdat recomputed check bits"),
    "wb.snt_cc04h":  ("tp", "wb: dcu_fill's pick launches the writeback; fill has no writeback send yet"),

    # ---- dcu_prb x1 -------------------------------------------------------
    "prb.pv_cc03h":   ("top:mlc_dcu_probe_valid", "prb: ccv_mlc_dcu_probe valid a cycle ahead"),
    "prb.prid_cc04h": ("top:mlc_dcu_probe_payload.req_id", "prb: payload at arrival 0"),
    "prb.pl_cc04h":   ("top:mlc_dcu_probe_payload.phys_addr[47:7]", "prb: the line, PA[47:7]"),
    "prb.pinv_cc04h": ("top:mlc_dcu_probe_payload.invalidate_or_downgrade", "prb: payload"),
    "prb.mm_cc04h":   ("tp", "prb: dcu_mshr's look answer; mshr has no such output yet"),
    "prb.mev_cc04h":  ("tp", "prb: dcu_mshr; no output yet"),
    "prb.mwt_cc04h":  ("tp", "prb: dcu_mshr; no output yet"),
    "prb.fwd_cc04h":  ("bctl.wdv_cc04h", "prb: 'each bank's fill write, from its flops': bctl wdv is the fill write W"),
    "prb.qtk_cc04h":  ("tp", "prb: the bank queue's take; bctl has no such output"),
    "prb.dl_cc04h":   ("tp", "prb: bank done; no output yet"),
    "prb.qdv_cc04h":  ("tp", "prb: bank done; no output yet"),
    "prb.qdid_cc04h": ("tp", "prb: bank done; no output yet"),
    "prb.wpo_cc05h":  ("tp", "prb: wb's probe marks; wb: 'the buffer's output to dcu_prb' not here yet"),
    "prb.wpi_cc05h":  ("tp", "prb: wb's probe marks; not here yet"),
    "prb.wd_cc05h":   ("tp", "prb: dcu_wb's buffers' data; wb's output to dcu_prb not here yet"),
    "prb.acr_cc04h":  ("top:dcu_mlc_probe_ack_credit", "prb: ccv_dcu_mlc_probe_ack's credit back"),

    # ---- dcu_mon x1 -------------------------------------------------------
    "mon.al_cc01h":    ("tp", "mon: dcu_bctl's arm lead; bctl has no such output"),
    "mon.ahit_cc02h":  ("tp", "mon: arm; no output yet"),
    "mon.aset_cc02h":  ("tp", "mon: arm; no output yet"),
    "mon.away_cc02h":  ("tp", "mon: arm; no output yet"),
    "mon.awarp_cc02h": ("tp", "mon: arm; no output yet"),
    "mon.wv_cc02h":    ("tp", "mon: write ports (banks, then the probe's); no output yet"),
    "mon.wset_cc02h":  ("tp", "mon: write ports; no output yet"),
    "mon.wway_cc02h":  ("tp", "mon: write ports; no output yet"),
    "mon.clr_cc02h":   ("top:rau_dcu_clr", "mon: ccv_rau_dcu_clr"),

    # ---- dcu_cred x1 ------------------------------------------------------
    "cred.er_cc04h": ("catb:bctl[{b}].ent_ret_cc04h", "bctl: each bank's entry credit back (MA-25)"),
    "cred.sr_cc04h": ("catb:bstd[{b}].ret_cc05h", "bstd: each bank's store-data credit back (MA-25)"),
    # ---- dcu_wake x1 ------------------------------------------------------
    "wake.iw_cc01h": ("cat:[top:mlc_dcu_probe_wake, top:mlc_dcu_rsp_wake, top:miu_dcu_req_wake]",
                      "wake: inbound wakes ccv_miu_dcu_req, ccv_mlc_dcu_rsp, ccv_mlc_dcu_probe (bit 0 first)"),
    "wake.lq_cc01h": ("tp", "wake: dcu_bctl busy term; bctl has no such output"),
    "wake.ms_cc01h": ("tp", "wake: dcu_mshr busy; no output"),
    "wake.sd_cc01h": ("tp", "wake: dcu_bstd busy; no output"),
    "wake.fb_cc01h": ("tp", "wake: dcu_fill busy; no output"),
    "wake.wb_cc01h": ("tp", "wake: dcu_wb busy; no output"),
    "wake.fx_cc01h": ("tp", "wake: dcu_fix busy; no output"),
    "wake.pr_cc01h": ("prb.pr_cc05h", "prb: 'dcu_wake: a probe buffer held'"),
    "wake.pk_cc01h": ("tp", "wake: dcu_park busy; no output"),

    # ---- dcu_pfcfg x1 -----------------------------------------------------
    "pfcfg.cv_cc01h":     ("top:cru_dcu_cfg_valid", "pfcfg: ccv_cru_dcu_cfg valid (LEAD) in 01"),
    "pfcfg.cop_cc02h":    ("top:cru_dcu_cfg_payload.cfg_op", "pfcfg: the access in 02"),
    "pfcfg.caddr_cc02h":  ("top:cru_dcu_cfg_payload.cfg_addr", "pfcfg: the access"),
    "pfcfg.cwdata_cc02h": ("top:cru_dcu_cfg_payload.cfg_wdata", "pfcfg: the access"),
    "pfcfg.kv_cc02h":     ("tp", "pfcfg: counter events; no child outputs them yet"),
    "pfcfg.kn_cc03h":     ("tp", "pfcfg: counter amounts; no child outputs them yet"),

    # ---- dcu_pf_tin x1 ----------------------------------------------------
    "pf_tin.tv_cc05h":    ("tp", "pf_tin: each bank's train event; no child outputs it yet"),
    "pf_tin.tuse_cc06h":  ("tp", "pf_tin: no output yet"),
    "pf_tin.tlate_cc06h": ("tp", "pf_tin: no output yet"),
    "pf_tin.tla_cc06h":   ("tp", "pf_tin: no output yet"),
    "pf_tin.clr_cc06h":   ("pfcfg.clr_cc04h", "pf_tin: dcu_pfcfg empty the slots"),

    # ---- dcu_pf_st x1 -----------------------------------------------------
    "pf_st.el_cc06h":    ("pf_tin.ol_cc06h", "pf_st: dcu_pf_tin's event lead"),
    "pf_st.ev_cc07h":    ("pf_tin.ov_cc07h", "pf_st: dcu_pf_tin event"),
    "pf_st.euse_cc07h":  ("pf_tin.ouse_cc07h", "pf_st: dcu_pf_tin event"),
    "pf_st.ela_cc07h":   ("pf_tin.ola_cc07h", "pf_st: dcu_pf_tin event line"),
    "pf_st.clr_cc07h":   ("pfcfg.clr_cc04h", "pf_st: dcu_pfcfg empty the table"),
    "pf_st.nl_cc08h":    ("pfcfg.nl_cc04h", "pf_st: PF_CTRL, dcu_pfcfg's flops"),
    "pf_st.smax_cc08h":  ("pfcfg.smax_cc04h", "pf_st: STRIDE_MAX"),
    "pf_st.train_cc08h": ("pfcfg.trn_cc04h", "pf_st: TRAIN"),
    "pf_st.nst_cc08h":   ("pfcfg.nst_cc04h", "pf_st: STREAMS_USED"),
    "pf_st.dist_cc08h":  ("pfcfg.dist_cc04h", "pf_st: DISTANCE"),
    "pf_st.deg_cc10h":   ("tp", "pf_st: the running degree (the throttle's); no throttle yet (pfcfg deg is the configured one)"),
    "pf_st.sfull_cc12h": ("pf_seq.sfull_cc16h", "pf_st: dcu_pf_seq full (MA rev 544)"),

    # ---- dcu_pf_seq x1 ----------------------------------------------------
    "pf_seq.tl_cc12h":   ("pf_st.tl_cc12h", "pf_seq: dcu_pf_st's trigger lead"),
    "pf_seq.tv_cc13h":   ("pf_st.tv_cc13h", "pf_seq: dcu_pf_st trigger"),
    "pf_seq.tpg_cc13h":  ("pf_st.tpg_cc13h", "pf_seq: dcu_pf_st"),
    "pf_seq.tn0_cc13h":  ("pf_st.tn0_cc13h", "pf_seq: dcu_pf_st"),
    "pf_seq.tend_cc13h": ("pf_st.tend_cc13h", "pf_seq: dcu_pf_st"),
    "pf_seq.tst_cc13h":  ("pf_st.tst_cc13h", "pf_seq: dcu_pf_st"),
    "pf_seq.clr_cc13h":  ("pfcfg.clr_cc04h", "pf_seq: dcu_pfcfg empty the sequencer"),

    # ---- dcu_pf_bq x1 -----------------------------------------------------
    "pf_bq.cl_cc12h":  ("pf_seq.cl_cc16h", "pf_bq: the sequencer's candidate lead"),
    "pf_bq.cla_cc13h": ("pf_seq.cla_cc17h", "pf_bq: candidate line"),
    "pf_bq.cbk_cc13h": ("pf_seq.cbk_cc17h", "pf_bq: candidate bank"),
    "pf_bq.clr_cc13h": ("pfcfg.clr_cc04h", "pf_bq: dcu_pfcfg empty the queues"),
    "pf_bq.pop_cc13h": ("bctl.ppop_cc04h", "pf_bq: dcu_bctl takes bank b's head"),
}


def _rsp(k):
    r = "rslot[%d]." % k
    return ("cat:[%sreq_id_cc07h, %sread_data_cc07h, %shit_cc07h, %sownership_granted_cc07h, "
            "%smlc_miss_cc07h, %scheck_bits_cc07h, rarb.srid_cc06h[%d +: 8]]"
            % (r, r, r, r, r, r, k * 8))


OUT = {
    "slot_guar":       ("rarb.lvl_cc06h", "rarb: lvl"),
    "dcu_mwake_valid": ("mon.mwv_cc04h", "mon: ccv_dcu_mwake"),
    "dcu_mwake_id":    ("mon.mwid_cc04h", "mon: ccv_dcu_mwake"),
    "dcu_miu_rsp_wake":      ("wake.ow_cc02h[0]", "wake: outbound order dcu_miu_rsp first"),
    "dcu_miu_fill_ntc_wake": ("wake.ow_cc02h[1]", "wake: dcu_miu_fill_ntc"),
    "dcu_miu_cred_wake":     ("wake.ow_cc02h[2]", "wake: dcu_miu_cred"),
    "dcu_mlc_req_wake":      ("wake.ow_cc02h[3]", "wake: dcu_mlc_req"),
    "dcu_mlc_probe_ack_wake": ("wake.ow_cc02h[4]", "wake: dcu_mlc_probe_ack"),
    "dcu_cru_err_wake":      ("wake.ow_cc02h[5]", "wake: dcu_cru_err"),
    "dcu_mlc_req_valid":   ("fill.mv_cc05h", "fill: the request's valid T+1"),
    "dcu_mlc_req_payload": ("cat:[fill.mrid_cc06h, fill.mpa_cc06h, fill.mcoh_cc06h, fill.mcid_cc06h, 0:1024]",
                            "tied 0, interim: fill: payload T+2; writeback_data tied 0 (no writeback send yet)"),
    "mlc_dcu_rsp_credit":  ("fill.crv_cc06h", "fill: ccv_mlc_dcu_rsp's credit back"),
    "mlc_dcu_rsp_stall":   ("0", "no stall source"),
    "mlc_dcu_probe_credit": ("prb.pcr_cc06h", "prb: the probe credit back"),
    "mlc_dcu_probe_stall": ("0", "no stall source"),
    "dcu_mlc_probe_ack_valid":   ("prb.av_cc05h", "prb: the ack's valid"),
    "dcu_mlc_probe_ack_payload": ("cat:[prb.arid_cc06h, prb.aack_cc06h, prb.adata_cc06h]", "prb: the payload a cycle on"),
    "dcu_cru_err_valid":   ("0", "tied: no dcu_err yet"),
    "dcu_cru_err_payload": ("0", "tied: no dcu_err yet"),
    "cru_dcu_cfg_credit":  ("pfcfg.crd_cc03h", "pfcfg: the access's credit in 03, a flop of its landing valid"),
    "cru_dcu_cfg_stall":   ("0", "no stall source"),
    "dcu_cru_cfg_rsp_valid":   ("pfcfg.rv_cc04h", "pfcfg: the response valid in 04"),
    "dcu_cru_cfg_rsp_payload": ("pfcfg.rdata_cc05h", "pfcfg: cfg_rdata in 05"),
    "dcu_cru_cfg_rsp_wake":    ("0", "tied 0, interim: dcu_wake has no outbound bit for it"),
    "dcu_miu_cred_valid":   ("cred.cv_cc05h", "cred: the OR of the returns, from its flop (MA 636 (2))"),
    "dcu_miu_cred_payload": ("cat:[cred.ent_cc06h, cred.std_cc06h]",
                             "cred: ent_ret and std_ret, each bank's bit, landing two cycles after their sources, a cycle behind the valid"),
}
for _k in range(4):
    OUT["dcu_miu_rsp_s%d_valid" % _k] = ("rarb.sv_cc06h[%d]" % _k, "rarb: D4 slot valid")
    OUT["dcu_miu_rsp_s%d_payload" % _k] = (_rsp(_k), "rslot[%d] fields; lead_req_id from rarb srid (LEAD)" % _k)
    OUT["miu_dcu_req_s%d_credit" % _k] = ("cap[%d].crd_cc03h" % _k, "cap: one credit per lookup taken, a dropped one's too (DI-278 (1))")
    OUT["miu_dcu_req_s%d_stall" % _k] = ("0", "no stall source")
    OUT["dcu_miu_fill_ntc_s%d_valid" % _k] = ("0", "tied: no fill notice yet")
    OUT["dcu_miu_fill_ntc_s%d_payload" % _k] = ("0", "tied: no fill notice yet")
