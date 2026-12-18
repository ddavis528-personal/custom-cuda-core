# SYU batch (TI-862 (6)(9)(10), TI-872, SA-24 (b), SI-8 (1), OI-442)

Base: OI's 4570baf19 (ccr-57eff422-5tdecg) decodes serial[3] at sched_attr bit 21
(kSerMonitor 8, kSerBarInit 9 in stub.h l.372). OI's kind 6/7 senders follow TI's rows
(OI-424, OI-425); until then 8/9 are serial-free uops.

To do (serial comes from cls, not a row field):
- New UopClass values (stub.h ~l.255, gen-ops refuses unknown cls l.155), e.g. kMonitor
  and kBarInit; serial ladders gen-ops sched_attr() l.589-614 and stub.h schedAttrOf
  l.425: kMonitor -> 8, kBarInit -> 9. gen-ops already packs bit 3 at kAttrSerialHiBit.
  W_CLS stays 4 bits at 16 classes.
- Append rows after SRD_SEL7 (and to `pinned`):
  BAR_INIT (ISA bar.init, fmt E op 00011: barid uimm6 [16:11], count uimm10 [26:17],
  no qualifier) cls kBarInit, nsrc 0, guard false.
  BAR_WAIT_PHASE (bar.wait.phase op 00100: @pq, barid uimm6, ps pidx2 [18:17]) cls
  kBarWait, pdata true, guard true (OOE reports kind 2 with shape.pdata, ooe_core l.4040).
- MONITOR flip (l.178; FA-29 (2)): nsrc 2, base_src 0, index_src 1, serial 8 (cls ->
  kMonitor; drop unread_fields; mem_op 6 arm per TI-802 still MIU's).
- C_FENCE's note (l.96) "bar.init and bar.wait.phase have no row yet" goes stale: fix.
- schema bar_kind 6 (monitor arm) and 7 (barrier init, init_count in phase_mask[9:0])
  doc + overlay (interfaces.json ~l.1601-1620); SYU stub handles kinds 6/7.
- Kernels in pin 40b24d4: syu_barcount1, syu_initover, syu_partexit (BAR_INIT),
  CP's barphase (BAR_INIT + BAR_WAIT_PHASE; no syu_barphase); TI-862 (10): barphase,
  barwait-unarrived, m0bar16, m0bar1024 join the directed list. None in check-kernel yet.
- Then pin to 7596190+ (O-102 semantics for syu_initover; CP-115) with AR-534.
