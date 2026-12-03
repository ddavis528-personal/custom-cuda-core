#!/usr/bin/env bash
# The PCA's formal proofs: the gate job check-pca-formal (TI-711 (4); WA rev
# 81, PI-6 M). TI adds the job and maps rtl/pca/ and test/pca/ to it in
# tools/gate-scope.py once this script is on PI's branch.
#
# Until rtl/pca/ holds the block (Phase 2), there is nothing to prove, and
# this says so in one line and exits 0. It claims nothing: no proof, no
# control. The list below is the plan, and it becomes the job's work when
# the RTL lands.
#
# Each proof runs at the reduced harness parameters that AR 494 allows: 4
# places (2 of each parity), 4 warps, 17 rows, credit depth 4, MIG_MAX 4, a
# 2-bit epoch, and 2 or more SECDED slices. The bench asserts every params
# require that names a shrunk parameter, and every report names its
# parameter set. It runs PDR, else BMC to 56 cycles (M4), at 900 s a proof
# (M8). Logic whose behavior depends on a count (pickers, encoders,
# counters, pointers, wrap) also gets a full-parameter BMC of 56 cycles or
# more, or the report names the sim bin that covers it.
#
# Environment: test/pca/pca_env_chk.sv instantiated as assumes, including
# the credit-liveness assume (RA 195) and the FET guarantees (AR 490).
#
#   proof (M1)                         mutant that must fail it (M6)
#   (a) no read before written         read-before-written
#   (b) a restore's rows contiguous     pca-interleave
#   (c) done after every credit home   early-done
#   (d) no valid after a ue            ecc-off
#   (e) bank rule (the macro's         bank-turn
#       sram_ce_every_other: free)
#   (f) write wait <= 6, tail <= 1,    kill-early-ack
#       kill ack <= 28
#   (h) enable off => idle             (the clock-gate miter, M5)
#   reported, not exit items: (g) the tracked row; M5 the gating miter.
#   SECDED (137,128) exhaustive is TI's, in tools/check-formal.sh (TI-711 (6)).
set -euo pipefail
cd "$(dirname "$0")/../.."
if ! ls rtl/pca/*.sv >/dev/null 2>&1; then
  echo "check-pca-formal: no rtl/pca yet (Phase 2): nothing proved, nothing claimed"
  exit 0
fi
echo "check-pca-formal: rtl/pca exists but its proofs are not written yet" >&2
exit 1
