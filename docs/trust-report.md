<!-- GENERATED FILE -- DO NOT EDIT.
     Produced by tools/gen-trust-report.py. Edit a source and regenerate;
     tools/verify.sh fails if this file is stale. -->

# Trust report — which numbers are still made up

Generated. Every module referencing a width nobody has decided,
so this is a build artifact rather than something to remember.

| Tier | Meaning | What moves |
|---|---|---|
| `ccv_params_pkg` | follows from a settled decision | nothing |
| `ccv_prov_pkg` | a sizing placeholder | the number |
| `ccv_prelim_pkg` | no decided encoding at all | the field's shape |

## Direct references

| File | Preliminary | Provisional |
|---|---|---|
| `rtl/clk/ccv_common_clk.sv` | — | `CCV_CG_HYST_W` |
| `rtl/common/ccv_common_csr_hdr.sv` | `CCV_L_W_CSR_WORD` | — |
| `rtl/common/ccv_common_err.sv` | `CCV_L_W_CSR_WORD` | — |
| `rtl/dcu/ccv_dcu.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/dcu/dcu_bctl.sv` | `CCV_L_W_COH_OP` | `CCV_DCU_BANK_AGE`, `CCV_DCU_BANK_QDEPTH`, `CCV_DCU_FILL_AGE`, `CCV_DCU_GAP`, `CCV_DCU_WAYPRED_BITS`, `CCV_DCU_WAYS`, `CCV_P_LINE_BYTES`, `CCV_P_W_PA`, `CCV_P_W_REQ_DCU_MLC`, `CCV_P_W_REQ_MIU_DCU`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_bdat.sv` | — | `CCV_DCU_WAYS`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_bord.sv` | — | `CCV_DCU_GAP`, `CCV_DCU_WAYS`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_bstd.sv` | `CCV_L_W_COH_OP` | `CCV_DCU_BANK_STDATA` |
| `rtl/dcu/dcu_btag.sv` | — | `CCV_DCU_WAYS`, `CCV_P_LINE_BYTES`, `CCV_P_W_PA`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_cap.sv` | `CCV_L_W_COH_OP` | `CCV_DCU_WAYPRED_BITS`, `CCV_P_LINE_BYTES`, `CCV_P_W_PA`, `CCV_P_W_REQ_MIU_DCU`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_fill.sv` | `CCV_L_W_COH_OP` | `CCV_DCU_WAYPRED_BITS`, `CCV_P_CORE_ID`, `CCV_P_LINE_BYTES`, `CCV_P_W_PA`, `CCV_P_W_REQ_DCU_MLC`, `CCV_P_W_REQ_MIU_DCU` |
| `rtl/dcu/dcu_fix.sv` | — | `CCV_DCU_WAYS`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_mon.sv` | — | `CCV_DCU_WAYS`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_mshr.sv` | `CCV_L_W_COH_OP` | `CCV_DCU_WAYPRED_BITS`, `CCV_P_LINE_BYTES`, `CCV_P_W_PA`, `CCV_P_W_REQ_DCU_MLC`, `CCV_P_W_REQ_MIU_DCU`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_park.sv` | — | `CCV_DCU_PARK_BANK`, `CCV_DCU_PARK_INFLIGHT`, `CCV_DCU_PARK_W`, `CCV_DCU_WAYS`, `CCV_P_W_REQ_MIU_DCU`, `CCV_W_DCU_SET` |
| `rtl/dcu/dcu_pf_bq.sv` | — | `CCV_P_LINE_BYTES`, `CCV_P_W_PA` |
| `rtl/dcu/dcu_pf_seq.sv` | — | `CCV_P_LINE_BYTES`, `CCV_P_W_PA` |
| `rtl/dcu/dcu_pf_st.sv` | — | `CCV_P_LINE_BYTES`, `CCV_P_W_PA` |
| `rtl/dcu/dcu_pf_tin.sv` | — | `CCV_P_LINE_BYTES`, `CCV_P_W_PA` |
| `rtl/dcu/dcu_rarb.sv` | — | `CCV_DCACHE_LOOKUPS`, `CCV_DCU_FILL_HOLD`, `CCV_DCU_PARK_W_FILL`, `CCV_P_W_REQ_MIU_DCU` |
| `rtl/dcu/dcu_rslot.sv` | — | `CCV_P_LINE_BYTES`, `CCV_P_W_REQ_MIU_DCU` |
| `rtl/dec/ccv_dec.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_W`, `CCV_P_W_KILL_EPOCH` |
| `rtl/dec/dec_emit.sv` | — | `CCV_P_W_FETCH_EPOCH` |
| `rtl/if/ccv_common_chk_credit.sv` | — | `CCV_P_TIMEOUT_N` |
| `rtl/include/dec_sel.svh` | — | `CCV_DECODE_WIDTH` |
| `rtl/include/ooe_pl.svh` | `CCV_L_W_MEM_OP`, `CCV_L_W_OPCODE`, `CCV_P_W_BYP_GROUP` | `CCV_P_W_CTA_SLOT`, `CCV_P_W_IMM`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_IDX`, `CCV_P_W_ROB_TAG`, `CCV_P_W_RS_IDX` |
| `rtl/miu/miu_a2.sv` | — | `CCV_DCU_SETS`, `CCV_DCU_WAYPRED_BITS`, `CCV_MEMOP_CREDITS`, `CCV_P_LINE_BYTES`, `CCV_P_W_REQ_MIU_DCU`, `CCV_W_PA_FOLD` |
| `rtl/miu/miu_agu8.sv` | — | `CCV_PRIV_WINDOWS` |
| `rtl/miu/miu_cred.sv` | — | `CCV_DCACHE_LOOKUPS`, `CCV_DCU_BANK_QDEPTH`, `CCV_DCU_BANK_STDATA` |
| `rtl/miu/miu_form.sv` | `CCV_L_W_MEM_OP` | `CCV_LANE_CONTEXTS`, `CCV_MEMOP_CREDITS`, `CCV_PRIV_WINDOWS`, `CCV_P_CORE_ID`, `CCV_P_W_CTA_SLOT`, `CCV_P_W_DEV_CORE` |
| `rtl/miu/miu_hitq.sv` | — | `CCV_MEMOP_CREDITS` |
| `rtl/miu/miu_ids.sv` | — | `CCV_MEMOP_CREDITS`, `CCV_P_W_REQ_MIU_DCU` |
| `rtl/miu/miu_late.sv` | — | `CCV_MEMOP_CREDITS`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_TAG`, `CCV_P_W_RS_IDX` |
| `rtl/miu/miu_lead.sv` | — | `CCV_MEMOP_CREDITS`, `CCV_PRIV_WINDOWS`, `CCV_P_W_REQ_MIU_DCU`, `CCV_W_PA_FOLD` |
| `rtl/miu/miu_mq.sv` | `CCV_L_W_MEM_OP` | `CCV_MEMOP_CREDITS`, `CCV_P_W_CTA_SLOT`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_TAG`, `CCV_P_W_RS_IDX` |
| `rtl/miu/miu_out.sv` | — | `CCV_MEMOP_CREDITS`, `CCV_P_W_ROB_TAG`, `CCV_P_W_RS_IDX` |
| `rtl/miu/miu_pair.sv` | `CCV_L_W_MEM_OP` | `CCV_LAT_MIU_PAIR_LAG`, `CCV_MEMOP_CREDITS`, `CCV_P_W_CTA_SLOT` |
| `rtl/miu/miu_pass.sv` | — | `CCV_DCU_SETS`, `CCV_MEMOP_CREDITS`, `CCV_P_LINE_BYTES`, `CCV_P_W_REQ_MIU_DCU`, `CCV_W_PA_FOLD` |
| `rtl/miu/miu_rcap.sv` | — | `CCV_P_W_REQ_MIU_DCU` |
| `rtl/miu/miu_rec.sv` | — | `CCV_MEMOP_CREDITS`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_TAG`, `CCV_P_W_RS_IDX` |
| `rtl/miu/miu_rec_rg.sv` | — | `CCV_MEMOP_CREDITS` |
| `rtl/miu/miu_rsp.sv` | `CCV_L_W_MEM_OP` | `CCV_MEMOP_CREDITS`, `CCV_P_W_CTA_SLOT`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_TAG`, `CCV_P_W_RS_IDX` |
| `rtl/miu/miu_snd.sv` | — | `CCV_MEMOP_CREDITS` |
| `rtl/miu/miu_tlb.sv` | — | `CCV_W_PA_FOLD` |
| `rtl/ooe/ccv_ooe.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/ooe/ooe_mempl.sv` | `CCV_L_W_MEM_OP` | `CCV_P_W_CTA_SLOT`, `CCV_P_W_ROB_IDX`, `CCV_P_W_RS_IDX` |
| `rtl/ooe/ooe_ren2.sv` | `CCV_OP_PRF_COPY` | `CCV_LANE_CONTEXTS`, `CCV_P_CORE_ID`, `CCV_P_FOOT_MIN_ADDR`, `CCV_P_FOOT_MIN_COLLECTIVE`, `CCV_P_FOOT_MIN_FP`, `CCV_P_FOOT_MIN_INT`, `CCV_P_FOOT_MIN_PRED`, `CCV_P_FOOT_MIN_SFU` |
| `rtl/ooe/ooe_sched.sv` | — | `CCV_MEMOP_CREDITS` |
| `rtl/ooe/ooe_wake.sv` | — | `CCV_LAT_BYP_PEN_INT_FP`, `CCV_LAT_BYP_PEN_SAME`, `CCV_LAT_BYP_PEN_SFU`, `CCV_LAT_COLLECTIVE`, `CCV_LAT_L1_CMPL`, `CCV_LAT_L1_WAKE`, `CCV_LAT_LANE`, `CCV_LAT_LANE_BYP`, `CCV_LAT_RCU`, `CCV_LAT_SFU` |
| `rtl/pca/ccv_pca.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_W` |
| `rtl/pca/pca_csr.sv` | `CCV_L_W_CSR_WORD` | — |
| `rtl/pca/pca_eng.sv` | — | `CCV_FET_MIG_BEATS` |
| `rtl/rau/rau_admit.sv` | — | `CCV_P_GRID_ENTRIES`, `CCV_P_MAX_CTA`, `CCV_P_RAU_SEARCH_LEN` |
| `rtl/rau/rau_ctx.sv` | — | `CCV_P_GRID_ENTRIES`, `CCV_P_MAX_CTA`, `CCV_P_RAU_MO_THRESH`, `CCV_P_W_RAU_MO`, `CCV_W_DEMOTION_THRESHOLD` |
| `rtl/rau/rau_intake.sv` | `CCV_L_W_GRID_SEL` | `CCV_DEMOTION_THRESHOLD`, `CCV_PROGRESS_THRESHOLD`, `CCV_P_GRID_ENTRIES`, `CCV_W_DEMOTION_THRESHOLD` |
| `rtl/rau/rau_kill.sv` | `CCV_L_W_CSR_WORD`, `CCV_L_W_GRID_SEL` | `CCV_P_GRID_ENTRIES`, `CCV_P_MAX_CTA`, `CCV_P_W_KILL_EPOCH`, `CCV_RAU_KILL_LIMIT` |
| `rtl/rcu/ccv_rcu.sv` | `CCV_L_OPERANDS_PER_LANE`, `CCV_L_W_CSR_WORD`, `CCV_L_W_OPCODE` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W`, `CCV_P_W_LANE_BYP_SEL`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_TAG` |
| `rtl/rcu/rcu_bank_slice.sv` | — | `CCV_P_PHYS_REGS`, `CCV_P_PHYS_ZERO` |
| `rtl/rcu/rcu_isd.sv` | — | `CCV_P_PHYS_ZERO`, `CCV_P_W_PHYS_REG` |
| `rtl/rcu/rcu_kill.sv` | — | `CCV_LAT_RCU_KILL_DRAIN`, `CCV_P_W_KILL_EPOCH` |
| `rtl/rcu/rcu_lanes.sv` | `CCV_L_OPERANDS_PER_LANE`, `CCV_L_W_OPCODE` | `CCV_LAT_LANE`, `CCV_LAT_LANE_BYP`, `CCV_LAT_SFU`, `CCV_P_PHYS_ZERO`, `CCV_P_PRED_ZERO`, `CCV_P_W_LANE_BYP_SEL`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_ROB_TAG` |
| `rtl/rcu/rcu_mem.sv` | — | `CCV_P_W_ROB_TAG` |
| `rtl/rcu/rcu_mig.sv` | — | `CCV_P_PHYS_ZERO`, `CCV_P_PRED_ZERO`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG` |
| `rtl/rcu/rcu_pred.sv` | — | `CCV_P_PRED_REGS`, `CCV_P_PRED_ZERO`, `CCV_P_W_PHYS_PRED` |
| `rtl/rcu/rcu_r.sv` | — | `CCV_P_PHYS_ZERO`, `CCV_P_PRED_ZERO`, `CCV_P_W_ROB_TAG` |
| `rtl/syu/ccv_syu.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_W`, `CCV_P_W_CTA_SLOT` |
| `rtl/syu/syu_ans.sv` | `CCV_MWAIT_BOUND` | — |
| `rtl/syu/syu_bar.sv` | — | `CCV_P_W_CTA_SLOT` |
| `rtl/syu/syu_bar_cnt.sv` | — | `CCV_P_W_CTA_SLOT` |
| `rtl/syu/syu_bar_pipe.sv` | — | `CCV_P_W_CTA_SLOT` |
| `rtl/syu/syu_bar_row.sv` | — | `CCV_P_W_CTA_SLOT` |
| `rtl/syu/syu_ctx.sv` | — | `CCV_P_MAX_CTA` |
| `rtl/syu/syu_front.sv` | — | `CCV_P_W_CTA_SLOT` |
| `rtl/top/dpi-shadow/dcu_dpi.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi-shadow/pca_dpi.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi-shadow/rcu_dpi.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_cru.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_dcu.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_dec.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_exb.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_fet.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_lane.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_miu.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_mlc.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_ooe.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_pca.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_rau.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_rcu.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_spm.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/dpi/ccv_syu.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/ports/ccv_miu_cr.svh` | — | `CCV_MEMOP_CREDITS` |
| `rtl/top/ports/ccv_ooe_cr.svh` | — | `CCV_MEMOP_CREDITS` |
| `rtl/top/stubs/ccv_cru.sv` | — | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_dcu.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_dec.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_exb.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_fet.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_lane.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_miu.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_mlc.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_ooe.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_pca.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_rau.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_rcu.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_spm.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `rtl/top/stubs/ccv_syu.sv` | `CCV_L_W_CSR_WORD` | `CCV_CG_HYST_QUIESCE`, `CCV_CG_HYST_STALL`, `CCV_CG_HYST_W` |
| `sim/dcu/dcu_block.cpp` | — | `CCV_DCU_BANK_AGE`, `CCV_DCU_BANK_QDEPTH`, `CCV_DCU_BANK_STDATA`, `CCV_DCU_FILL_HOLD`, `CCV_DCU_PARK`, `CCV_DCU_PARK_BANK`, `CCV_DCU_PARK_INFLIGHT`, `CCV_DCU_PARK_W`, `CCV_DCU_PARK_W_FILL`, `CCV_DCU_SETS`, `CCV_DCU_UE_TRACK`, `CCV_DCU_WAYPRED_BITS`, `CCV_DCU_WAYPRED_SEL`, `CCV_DCU_WAYS` |
| `sim/dcu/dcu_core.cpp` | — | `CCV_DCU_LOAD_QUEUE_BOUND`, `CCV_DCU_WAYPRED_BITS`, `CCV_LAT_L1_HIT` |
| `sim/dcu/dcu_core.h` | — | — |
| `sim/dcu/dcu_p1.cpp` | — | `CCV_DCU_BANK_AGE`, `CCV_DCU_SETS`, `CCV_DCU_WAYS` |
| `sim/dcu/dcu_test.cpp` | — | `CCV_DCU_FILL_ANSWER_BOUND`, `CCV_DCU_LOAD_QUEUE_BOUND`, `CCV_DCU_RSP_STAGE_BOUND`, `CCV_DCU_STORE_READ_BOUND` |
| `sim/dec/dec_core.cpp` | — | `CCV_DEC_KILL_ACK_BOUND`, `CCV_P_DECQ_WARP_MAX` |
| `sim/dec/dec_core.h` | — | — |
| `sim/dec/dec_test.cpp` | — | `CCV_DEC_KILL_ACK_BOUND` |
| `sim/fet/fet_block.cpp` | — | `CCV_FAIR_N`, `CCV_FET_ICACHE_SETS` |
| `sim/fet/fet_core.cpp` | — | `CCV_FET_KILL_ACK_BOUND`, `CCV_FET_MIG_WAIT_BOUND` |
| `sim/fet/fet_test.cpp` | — | — |
| `sim/miu/miu_block.cpp` | — | `CCV_DCU_BANK_QDEPTH`, `CCV_DCU_BANK_STDATA`, `CCV_MIU_DISCARD_BOUND`, `CCV_MIU_KILL_CMPL_BOUND`, `CCV_MIU_KILL_QUIESCE`, `CCV_P_TIMEOUT_MEM` |
| `sim/ooe/ooe_block.cpp` | — | `CCV_DONE_SLOT_RCU`, `CCV_LAT_L1_MISS_WAKE` |
| `sim/ooe/ooe_core.cpp` | — | `CCV_LAT_LANE`, `CCV_LAT_LANE_BYP`, `CCV_P_BR_CKPTS`, `CCV_P_W_FETCH_EPOCH` |
| `sim/ooe/ooe_core.h` | — | — |
| `sim/ooe/ooe_test.cpp` | — | `CCV_P_FOOT_MIN_FP` |
| `sim/pca/pca_block.cpp` | — | `CCV_PCA_RESTORE_BOUND` |
| `sim/pca/pca_core.cpp` | — | `CCV_PCA_KILL_ACK_BOUND`, `CCV_PCA_RESTORE_BOUND` |
| `sim/pca/pca_core.h` | — | — |
| `sim/pca/pca_test.cpp` | — | `CCV_PCA_RESTORE_BOUND` |
| `sim/rau/rau_core.cpp` | — | `CCV_MIU_KILL_QUIESCE` |
| `sim/rau/rau_core.h` | — | — |
| `sim/rau/rau_test.cpp` | — | — |
| `sim/rau/rtl-wip/ccv_rau.sv` | `CCV_L_W_CSR_WORD`, `CCV_L_W_GRID_SEL` | `CCV_CG_HYST_W`, `CCV_P_GRID_ENTRIES`, `CCV_P_MAX_CTA`, `CCV_W_DEMOTION_THRESHOLD` |
| `sim/rau/rtl-wip/dproto/base.sv` | — | `CCV_P_GRID_ENTRIES`, `CCV_P_MAX_CTA`, `CCV_P_RAU_MO_THRESH`, `CCV_P_W_RAU_MO`, `CCV_W_DEMOTION_THRESHOLD` |
| `sim/rcu/rcu_block.cpp` | — | — |
| `sim/rcu/rcu_core.cpp` | — | `CCV_LAT_LANE`, `CCV_LAT_LANE_BYP` |
| `sim/rcu/rcu_core.h` | — | `CCV_LAT_RCU`, `CCV_LAT_RCU_KILL_DRAIN` |
| `sim/rcu/rcu_test.cpp` | — | `CCV_LAT_LANE_BYP`, `CCV_LAT_RCU_ADDR`, `CCV_LAT_RCU_KILL_DRAIN` |
| `sim/skel/kernel.cpp` | `CCV_L_W_TL_IN`, `CCV_L_W_TL_OUT` | `CCV_DCU_BANK_QDEPTH`, `CCV_DCU_BANK_STDATA`, `CCV_DCU_SETS`, `CCV_DCU_UE_TRACK`, `CCV_DCU_WAYS`, `CCV_FAIR_N`, `CCV_LAT_LANE`, `CCV_LAT_LANE_BYP`, `CCV_LAT_SFU`, `CCV_P_GRID_ENTRIES`, `CCV_P_TIMEOUT_MEM`, `CCV_P_TIMEOUT_MEMOP` |
| `sim/skel/migbeats.h` | — | `CCV_W_FET_MIG_STATE` |
| `sim/skel/ooe.cpp` | — | `CCV_DONE_SLOT_RCU` |
| `sim/skel/portdump.cpp` | — | `CCV_P_PHYS_REGS` |
| `sim/skel/stub.h` | — | `CCV_DCU_SETS`, `CCV_DCU_WAYPRED_BITS` |
| `sim/syu/syu_core.cpp` | — | `CCV_SYU_KILL_ACK_BOUND` |
| `sim/syu/syu_core.h` | — | — |
| `sim/syu/syu_test.cpp` | — | `CCV_SYU_KILL_ACK_BOUND` |
| `test/cg/tb_cg_clk.sv` | — | `CCV_CG_HYST_W` |
| `test/cg/tb_cg_csr_hdr.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/cg/tb_cg_err.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/dcu/bctl_tb.cpp` | — | — |
| `test/dcu/bord_tb.cpp` | — | — |
| `test/dcu/cap_tb.cpp` | — | — |
| `test/dcu/fill_tb.cpp` | — | — |
| `test/dcu/mpick_tb.cpp` | — | — |
| `test/dcu/mshr_tb.cpp` | — | — |
| `test/dcu/park_tb.cpp` | — | — |
| `test/dcu/rarb_tb.cpp` | — | — |
| `test/dcu/tb_cg_dcu_clk.sv` | — | `CCV_CG_HYST_W` |
| `test/dcu/tb_cg_dcu_hdr.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/dec/dec_tb.cpp` | — | — |
| `test/dec/dec_tbtop.sv` | — | `CCV_P_W_FETCH_EPOCH`, `CCV_P_W_KILL_EPOCH` |
| `test/dec/tb_cg_dec_csr_hdr.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/formal/fv_clk_gate.sv` | — | `CCV_CG_HYST_W` |
| `test/formal/fv_link.sv` | — | `CCV_P_TIMEOUT_N` |
| `test/miu/a2_tb.cpp` | — | — |
| `test/miu/ids_tb.cpp` | — | — |
| `test/miu/late_tb.cpp` | — | — |
| `test/miu/mq_tb.cpp` | — | — |
| `test/miu/out_tb.cpp` | — | — |
| `test/miu/pass_tb.cpp` | — | — |
| `test/miu/rec_tb.cpp` | — | — |
| `test/miu/rec_top.sv` | — | `CCV_MEMOP_CREDITS`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_TAG`, `CCV_P_W_RS_IDX` |
| `test/miu/rsp_tb.cpp` | — | — |
| `test/miu/tlb_tb.cpp` | — | — |
| `test/neg/tb_credit_neg.sv` | — | `CCV_P_TIMEOUT_N` |
| `test/ooe/ooe_pl_tb.sv` | — | `CCV_P_W_RS_IDX` |
| `test/ooe/ooe_trio.sv` | — | `CCV_LAT_L1_CMPL`, `CCV_LAT_L1_WAKE` |
| `test/ooe/pl_tb.cpp` | — | — |
| `test/ooe/rename_tb.cpp` | — | — |
| `test/pca/eng_tb.cpp` | — | — |
| `test/pca/fv_div.sv` | — | `CCV_FET_MIG_BEATS` |
| `test/pca/fv_eng.sv` | — | `CCV_FET_MIG_BEATS` |
| `test/pca/tb_cg_pca_clk.sv` | — | `CCV_CG_HYST_W` |
| `test/pca/tb_cg_pca_err.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/pca/tb_cg_pca_hdr.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/phys/tb_seq_rpt.sv` | — | `CCV_P_TIMEOUT_N` |
| `test/rau/kill_tb.cpp` | — | — |
| `test/rau/tb_cg_rau_clk.sv` | — | `CCV_CG_HYST_W` |
| `test/rau/tb_cg_rau_hdr.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/rcu/ccv_rcu_svh.sv` | — | `CCV_P_PHYS_REGS`, `CCV_P_PHYS_ZERO`, `CCV_P_PRED_REGS`, `CCV_P_PRED_ZERO` |
| `test/rcu/kill_tb.cpp` | — | — |
| `test/rcu/killsleep_tb.cpp` | — | — |
| `test/rcu/lanes_tb.cpp` | — | — |
| `test/rcu/mem_tb.cpp` | — | — |
| `test/rcu/mig_tb.cpp` | — | — |
| `test/rcu/r_tb.cpp` | — | — |
| `test/rcu/rcu_q53_chk.sv` | — | `CCV_LAT_LANE`, `CCV_LAT_SFU`, `CCV_P_PHYS_REGS`, `CCV_P_PHYS_ZERO`, `CCV_P_PRED_REGS`, `CCV_P_PRED_ZERO`, `CCV_P_W_PHYS_PRED`, `CCV_P_W_PHYS_REG`, `CCV_P_W_ROB_TAG` |
| `test/rcu/tb_cg_rcu_clk.sv` | — | `CCV_CG_HYST_W` |
| `test/rcu/tb_cg_rcu_csr_hdr.sv` | `CCV_L_W_CSR_WORD` | — |
| `test/smoke/credit_smoke.sv` | — | `CCV_P_TIMEOUT_N` |
| `test/syu/syu_bar_cnt_tb.sv` | — | `CCV_P_W_CTA_SLOT` |
| `test/syu/syu_bar_pipe_tb.sv` | — | `CCV_P_W_CTA_SLOT` |
| `test/syu/syu_bar_row_tb.sv` | — | `CCV_P_W_CTA_SLOT` |
| `test/syu/syu_bar_tb.sv` | — | `CCV_P_W_CTA_SLOT` |
| `test/syu/syu_front_tb.sv` | — | `CCV_P_W_CTA_SLOT` |
| `test/syu/tb_cg_syu_clk.sv` | — | `CCV_CG_HYST_W` |
| `test/syu/tb_cg_syu_hdr.sv` | `CCV_L_W_CSR_WORD` | — |

## Reach a source scan cannot see

A module that carries one of these payload structs depends on a
preliminary width without naming the package, so it does not
appear above. **14 of 71 channels** carry at least one
preliminary field:

| Channel | Preliminary fields |
|---|---|
| `ccv_cru_rau_cfg` | `kill_grid` |
| `ccv_dcu_mlc_req` | `coh_op` |
| `ccv_dec_ooe_uop` | `uop_class`, `sched_attr`, `mem_op`, `opcode` |
| `ccv_exb_ext_out` | `tl_out` |
| `ccv_exb_mlc_rsp` | `probe_type` |
| `ccv_ext_exb_in` | `tl_in` |
| `ccv_miu_dcu_req` | `coh_op` |
| `ccv_miu_fet_itlb` | `itlb_refill` |
| `ccv_miu_spm_req` | `spm_op` |
| `ccv_mlc_exb_req` | `coh_op`, `ownership_class` |
| `ccv_ooe_miu_memop` | `mem_op` |
| `ccv_ooe_rcu_issue` | `bypass_group`, `opcode`, `lead_opcode` |
| `ccv_rau_cru_grid_evt` | `grid_tag` |
| `ccv_rcu_lane_ops` | `sec_opcode`, `operand`, `sec_opnd_pos`, `sec_opnd_width`, `operand_byp` |

## High-churn parameters

Churn rates the FIELD, not the number. **High** means a per-block
session is likely to change the field's shape, so code that
pattern-matches on its contents will need rewriting — as opposed
to code that merely carries it, which will not.

| Parameter | Value | Churn | Decided by |
|---|---|---|---|
| `CCV_L_OPERANDS_PER_LANE` | 3 | **HIGH** | RCU/LANE session -- see the src_arch vs operand mismatch |
| `CCV_L_PRF_LANE_READ_BITS` | 4096 | **HIGH** | RCU/LANE session, with CCV_L_OPERANDS_PER_LANE |
| `CCV_L_W_OPCODE` | 9 | **HIGH** | ISA opcode census, then DEC/OOE/RCU agree the hops |
| `CCV_L_W_TL_IN` | 1180 | **HIGH** | EXB session -- flattened bundle or separate TL channels |
| `CCV_L_W_TL_OUT` | 1229 | **HIGH** | EXB session -- flattened bundle or separate TL channels |
| `CCV_L_W_TL_SOURCE` | 8 | **HIGH** | EXB session -- flattened bundle or separate TL channels |
| `CCV_L_W_COH_OP` | 4 | med | MLC/EXB session, once the TL-C subset is chosen |
| `CCV_L_W_CSR_ADDR` | 16 | med | CRU session -- the CSR fabric has no topology yet |
| `CCV_L_W_GRID_SEL` | 8 | med | RAU / CRU sessions |
| `CCV_L_W_MEM_OP` | 4 | med | MIU block session |
| `CCV_L_W_OWNERSHIP` | 3 | med | MLC/EXB session, alongside CCV_L_W_COH_OP |
| `CCV_L_W_PROBE_TYPE` | 2 | med | MLC/EXB session, alongside CCV_L_W_COH_OP |
| `CCV_MWAIT_BOUND` | 65536 | med | AR, from OI's run with monitored waits |
| `CCV_P_BYP_GROUPS` | 8 | med | LANE per-block session (register OA-4) |
| `CCV_P_LAT_CLASSES` | 8 | med | LANE per-block session (register OA-4) |
| `CCV_P_W_BYP_GROUP` | 3 | med | LANE per-block session (register OA-4) |
| `CCV_P_W_SCHED_ATTR` | 22 | med | DEC per-block session, with the LANE and RCU op-class list (A-62, A-66) |
| `CCV_L_W_CLASS` | 3 | low | DEC block session -- is class derivable from opcode? |
| `CCV_L_W_CSR_WORD` | 6 | low | AR 520, TI-801: a slot is sent [7:2] only |
| `CCV_L_W_ITLB_ENTRY` | 64 | low | MMU session, with the page-table format |
| `CCV_L_W_SPM_OP` | 2 | low | SPM block session |
| `CCV_OP_PRF_COPY` | 511 | low | generated |
