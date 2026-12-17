#!/usr/bin/env bash
# Build and run the SYU model's unit tests (sim/syu/syu_test.cpp): the SYU
# tab's cycles and rules at the core's decoded interface. Needs the
# generated parameters (python3 tools/gen-params.py).
# Then every CCV_BREAK the core reads, the suite under each: each must be
# caught by some test (--controls).
# The last line, 'syu-test: all passed', comes only when both pass.
# Usage: sim/syu/run-tests.sh   (CCV_BUILD names the build root, default build)
set -euo pipefail
cd "$(dirname "$0")/../.."
out="${CCV_BUILD:-build}/syu"
mkdir -p "$out"
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/syu \
    sim/syu/syu_core.cpp sim/syu/syu_test.cpp -o "$out/syu-test"
"$out/syu-test"
"$out/syu-test" --controls
echo 'syu-test: all passed'
