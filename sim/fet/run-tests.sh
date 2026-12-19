#!/usr/bin/env bash
# FET's unit tests and port-exact microtests (sim/fet/fet_test.cpp), then
# every negative control, each of which some test must catch. The gate's
# fet_unit section (IN-88) runs this; its last line is the result.
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/fet
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/include -Isim/skel -Isim/generated -Isim/fet \
  sim/fet/fet_predecode.cpp sim/fet/fet_core.cpp sim/fet/fet_test.cpp \
  -o build/fet/fet-test
build/fet/fet-test
build/fet/fet-test --controls
n=$(build/fet/fet-test --count)
echo "fet-test: all passed ($n tests)"
