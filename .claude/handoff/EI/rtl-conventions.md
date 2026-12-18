# DEC RTL: conventions to follow (survey of rtl/rcu and the gate, 2026-12-18)

Spec: DEC tab D13 (rev 62, per-block specs doc DJeg9Hh8rkPDecq4hrAz35, DEC node
1d1fdcda-739e). Modules: dec_slot x4 (one unit), dec_emit, dec_ctl under
ccv_dec (wires only). Order (D13 item 11): 1 dec_slot receivers/decoders/queue
write; 2 sel_fn + pop; 3 dec_emit; 4 dec_ctl; 5 ccv_dec behind CCV_DEC_IMPL.

## Traps
- A `module ccv_dec` under rtl/ makes dec an RTL top (tools/ccv_links.py:169):
  params/links.json lists dec no_flop "all", refused for an RTL top. Use the
  interim-top escape as OOE does: rtl/dec/ccv_dec.tp.txt (rtl/ooe/ccv_ooe.tp.txt).
- Don't copy RCU's v95 forms (`wire x = y;`): CCV-L31. Copy rtl/pca/pca_div.sv.
- lint-rtl BLOCK_ARCH (:358) has no rtl/dec -> CCV-L23 signer defaults to AR;
  ask IN to add ("rtl/dec/","FA") (FA-33 covers the gate side).

## Registration (all by glob; no filelist)
- Units: test/dec/cg-units.json (flops) and test/dec/ngd-units.json (no flops);
  every rtl/** module needs a timing unit. Shape (test/rcu/cg-units.json):
  {"name","module","files":[...],"params":{},"clock":"dec_core_clk",
   "bench":{"build":"test/dec/cg-build.sh <unit> {dir}","run":"{dir}/tb --cg {scenario} {vcd}","scope":"<mod>"}}
- Benches: test/dec/<mod>_tb.cpp (Verilator --cc --exe --build --assert),
  built by test/dec/cg-build.sh (a case per unit), run by test/dec/run-rtl.sh
  (one PASS per bench). Contract: --cg <idle|medium|high> <vcd>, --control
  <name> must fail (log matches "CCV <assert> failed"), prints PASS/FAIL.
- IN adds: verify.sh job (like job_rcu_rtl), gate-scope MAP for rtl/dec,
  test/dec; BLOCK_ARCH. EI owns rtl/dec/*, *.ngd.json, test/dec/*.

## Naming and stage tags
- Modules: ccv_dec top, dec_<name> subs (letter d). One module per file.
- Stage suffix `_cdNNh` (STAGE_RE lint-rtl.py:156): cd00h R, cd01h X, cd02h E.
  Every module-level net of a module with always_ff; ports exempt; clocks
  `_clk`, reset taps `rst_rNNh` exempt. Flop out = max(in)+1 (CCV-L23).
- Header: `//===-- file - desc --===//` banner and `// Spec:` line (CCV-L11).
- `logic x; assign x = e;` only (no wire/reg, no init on decl), declare before use.

## Reset and clock gating (pca_div.sv:103-140)
    logic rst_cd01h_n; (* keep *) logic rstd_cd02h_n;
    always_ff @(posedge dec_core_clk) begin rst_cd01h_n <= rst_n; rstd_cd02h_n <= rst_cd01h_n; end
    logic rst_r02h; assign rst_r02h = !rstd_cd02h_n;
    logic q_en_cd01h; assign q_en_cd01h = <own flop>;   // CG-5
    always_ff @(posedge dec_core_clk) if (q_en_cd01h) begin ... end   // no else
- Register driving an output: a (* keep *) copy, same enable (rcu_kill.sv:113).
- Block top: ccv_common_clk u_cg (ccv_rcu.sv:62-78); children flop rst_n.

## ngd.json
{"module":"m","ports":{"p":{"arrival"|"required":N,"by","date","why"}}};
defaults: output required 12, input arrival 13. Inner helper: {"inner":true}.

## Assertions
`include "ccv_assert.svh"; `define CCV_CLK dec_core_clk; `define CCV_RST rst_r02h;
`CCV_ASSERT(name, expr); `undef both at end. CCV_CHECK gates checker ports.

## ccv_ops_pkg today
W_OPCODE 9, N_OPS 153, ccv_op_attr(opc) -> ccv_op_attr_t {cls[3:0], nsrc[2:0],
gdst, pread, pwrite, guard, pdata, cross_lane, pxfer, ret, chw[1:0], shared,
slots[1:0], fet_kind[2:0], sched_attr[21:0], imm_kind[2:0]}; ccv_op_enc(opc),
ccv_op_of(w), ccv_op_unclaimed(w), ccv_pext(w, m). Missing for DEC: the rest of
OpInfo (disp_imm, ...), operand roles, ranges -> EI-19 / FA-32 to TI.

## Ports (rtl/top/ports/ccv_dec_ports.svh)
core_clk, rst_n, kill_valid, kill_warp_mask[31:0], kill_epoch[1:0], kill_ack,
kill_ack_epoch[1:0], csr_valid/req[38:0]/rsp[33:0]/credit,
fet_dec_instr_sK_{valid,payload,credit,stall} K=0..7, fet_dec_instr_wake,
dec_ooe_uop_sK_{...} K=0..5, dec_ooe_uop_wake, clk_gated (CCV_CHECK).
Payload structs in rtl/generated/ccv_interfaces.svh (ccv_fet_dec_instr_t,
ccv_dec_ooe_uop_t). RTL in the SV host: check-sv-hosted.sh:297-345 (RCU's
CCV_SVH_RCU_RTL, test/rcu/svh.py prep, a shadow compare) -- TI's.
