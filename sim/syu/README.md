# sim/syu: SI's SYU model

The SYU model's home (SA-28). SI owns every file here. `docs/syu-impl.md` is
SI's start doc, and the SYU tab of the per-block specs (S12) is its spec.

- `CCV_SYU_IMPL=model` selects the model, and `stub` (the default) selects the
  skeleton's `Syu` stub in `sim/skel/kernel.cpp`. The stub stays the default in
  both hosts until the model passes M0.
- The model defines `std::unique_ptr<Block> makeSyuModel(int inst, Kernel &k)`
  in namespace `ccv::skel`. Until SI appends its `.cpp` files to
  `sim/skel/blocks.list`, that symbol is weak and unlinked, and `=model` stops
  the run instead of running the stub in its place.
- Like every block, the model reads only its own receivers and writes only its
  own senders (`sim/skel/stub.h`, the swap boundary).
