# sim/syu: SI's SYU model

The SYU model's home (SA-28). SI owns every file here. `docs/syu-impl.md` is
SI's start doc, and the SYU tab of the per-block specs (S12) is its spec.

- `CCV_SYU_IMPL=model` selects the model, and `stub` (the default) selects the
  skeleton's `Syu` stub in `sim/skel/kernel.cpp`. The stub stays the default in
  both hosts until the model passes M0.
- The model defines `std::unique_ptr<Block> makeSyuModel(int inst, Kernel &k)`
  in namespace `ccv::skel` (`syu_block.cpp`, over the core in `syu_core.cpp`),
  both listed in `sim/skel/blocks.list`. Unlisted, the weak symbol is
  unlinked and `=model` stops the run instead of running the stub in its place.
- `CCV_SYU_CRU` (default 1) sends timed waits to CRU; `CCV_SYU_STATS=1` prints
  S13's figures. `sim/syu/run-tests.sh` runs the unit tests, the controls and
  the census; check-kernel's SYU section runs wait under the model, with
  TI's twake-no-restore as its control (TI-899).
- Like every block, the model reads only its own receivers and writes only its
  own senders (`sim/skel/stub.h`, the swap boundary).
