# RH experiment scratch (gate-scratch/RH-exp)

Never merged or gated. Base: release 44b3e3bb.

- `test/kernels/stream{w8,w16,w32,x2,x4}`: RH's stream variants of `test/kernels/stream`.
  - w8/w16/w32: one CTA of 8/16/32 warps, and `R13` = 256/512/1024 words.
  - x2/x4: the line step is doubled or quadrupled (`MOVI R13, 64|128; C_MOV R7,R1; C_SHLI R7,1|2`).
  - Oracles: `tools/gen-oracle.sh` at compiler pin 6536de5.
- `rh-exp/patches/wa3-44b3e3bb-optbport-iso.patch`: the scratch MIU/OOE diff on 44b3e3bb. Its knobs are all off by default:
  - `RH_OPTB`, `RH_NO_RECDUE`, `RH_NO_CMPLSENT` (WA-3 B);
  - `CCV_MIU_BEAT_NOSEND`, `CCV_OOE_DROP_SAFE` (OI-310).
- `rh-exp/patches/oa558-9e1e6d7e-rh-local.patch`: the old k4 tree's local patches on 9e1e6d7e: OPTB (`CCV_MIU_OPTB`), rcu1024, RAU modes, k2 counters.
- `rh-exp/oa526`: run and build scripts for the PF-55 series.
  - `buildlib.sh`, `setp.py` and `fixp.py` set the params. BASE is `CCV_MIU_MEMOPS_INFLIGHT=160 CCV_P_TIMEOUT_MEMOP=262144 CCV_P_TIMEOUT_UOP=262144 CCV_P_RS_MIU=128`, with each `build*.txt` line's extras on top.
  - `one.sh` runs one kernel.
  - Paths assume `/home/user/rh-jobs/...`.
- `rh-exp/wa3`: WA-3 arms. `rh-exp/bis`: the stream-regression bisect (lever: 95bba6209, the safe beat).
