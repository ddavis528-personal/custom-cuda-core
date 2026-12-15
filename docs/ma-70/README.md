# MA-70: the DCU hardware prefetcher's model (PF-62)

- `sim/dcu/dcu_pf.h` (MA's, header-only): the prefetcher. Nothing includes
  it on this branch yet.
- `dcu-pf-hook.patch`: the hook in DI's `dcu_core.h`, `dcu_core.cpp` and
  `dcu_block.cpp`, against DI's gate-scratch/DI-main e1f32733f (A0b), at the
  five points DI-191 agreed. DI owns those files and applies it; the patch
  is the reference, not a merge.
- Off (`CCV_DCU_PF` unset) dcu_core never builds or calls it, and every run
  is bit-exact with the unmodified model. The knobs are `CCV_DCU_PF_*`
  (dcu_block.cpp); the defaults are the price in the MA tab of the
  register (the response to AR 510).
