# Decisions and params AR tracks (moved word for word from AR.md, 2026-12-15)

## Decided recently (DA tab)
- **DA 114:** C9 approved. **DA 116:** RCU in-side 13 / OOE out 0;
  miu_rcu_data keeps its flop.
- **DA 117/118:** MA is the MIU and DCU architect; MI and DI implement.
  **DA 119:** model first, covering every important event.
- **DA 120:** owners may move NGD budgets that convergence times. Architects
  keep:
  - unmeasured-parent budgets;
  - block-boundary and lead budgets;
  - child ports wired to the boundary.
- **DA 121:**
  - (a) L1 built for 512 KiB (8 ways × 512 sets × 128 B), configured down by
    sets, with the 512 KiB hit latency at every size. TI sets CCV_DCU_SETS
    512 on ti-nohit. PF-51 (variable latency per size) is MA's.
  - (b) MIU and DCU stay separate. The merge is decided in Phase 2, on MI/DI's
    timing model plus AR's PF-33/PF-47 at 512 KiB.
  - MA-13 still holds: MI and DI start only once the grill-me is finished,
    Daniel's summary is delivered and everything is documented.

- **DA 124 (two rows, .125982 and .127235):** the machine-error system
  (AR 370) and SPM as RF (AR 371).

## Params at HEAD
- L1: HIT_BASE 7, RCU_ADDR_BASE 1, L1_WAKE 13, L1_CMPL 14, L1_NOHIT 9.
  Hit 8 gives 14/15; hit 9 gives 15/16; base 5 gives ADDR 5, WAKE 17,
  CMPL 18, NOHIT 13.
- DCU 64 sets now (512 on ti-nohit). CCV_L_PAGE_SHIFT 16.
