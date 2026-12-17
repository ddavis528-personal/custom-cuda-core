#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/dec
g++ -std=c++17 -O2 -Wall -Wextra -Werror -Isim/generated -Isim/dec \
    sim/dec/dec_core.cpp sim/dec/dec_test.cpp -o build/dec/dec-test
build/dec/dec-test "$@"
