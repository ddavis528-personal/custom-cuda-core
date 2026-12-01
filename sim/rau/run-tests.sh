#!/usr/bin/env bash
# Build and run the RAU model's unit tests (sim/rau/rau_test.cpp): the RAU
# tab's cycles at the core's decoded interface, and the refusals. Needs the
# generated parameters (python3 tools/gen-params.py).
# Then every CCV_BREAK the core reads, the suite under each: each must be
# caught by some test (--controls).
# Usage: sim/rau/run-tests.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/rau
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/rau \
    sim/rau/rau_core.cpp sim/rau/rau_test.cpp -o build/rau/rau-test
build/rau/rau-test
build/rau/rau-test --controls
