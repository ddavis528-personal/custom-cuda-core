#!/usr/bin/env bash
# Build and run the RAU model's unit tests (sim/rau/rau_test.cpp): the RAU
# tab's cycles at the core's decoded interface, and the refusals. Needs the
# generated parameters (python3 tools/gen-params.py).
# Then every CCV_BREAK the core reads, the suite under each: each must be
# caught by some test (--controls).
# The last line, 'rau-test: all passed', comes only when both pass; the
# gate's check-rau-unit holds it exactly (task 118).
# Usage: sim/rau/run-tests.sh   (CCV_BUILD names the build root, default build)
set -euo pipefail
cd "$(dirname "$0")/../.."
out="${CCV_BUILD:-build}/rau"
mkdir -p "$out"
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/rau \
    sim/rau/rau_core.cpp sim/rau/rau_test.cpp -o "$out/rau-test"
"$out/rau-test"
"$out/rau-test" --controls
echo 'rau-test: all passed'
