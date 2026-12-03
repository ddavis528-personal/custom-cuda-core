#!/usr/bin/env bash
# Build and run the PCA model's unit tests (sim/pca/pca_test.cpp): the PCA
# tab's cycles at the core's decoded interface, its bins, its refusals and
# its negative controls. Needs the generated parameters
# (python3 tools/gen-params.py). Prints "pca-test: all passed (N tests)".
# Usage: sim/pca/run-tests.sh [-v]
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/pca
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/pca \
    sim/pca/pca_core.cpp sim/pca/pca_test.cpp -o build/pca/pca-test
build/pca/pca-test "$@"
