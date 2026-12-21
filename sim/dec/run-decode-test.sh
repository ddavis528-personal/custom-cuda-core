#!/usr/bin/env bash
# The decoder's word-by-word test (dec_decode_test.cpp), linked against a
# built skeleton's objects: run-decode-test.sh [build dir, default build/skel].
# It needs the generated kOpEnc with operand roles, kOpRanges and
# kOpUnclaimed (TI's gen-ops), and the skeleton built first (check-skel.sh).
set -euo pipefail
cd "$(dirname "$0")/../.."
B=${1:-build/skel}; [ $# -gt 0 ] && shift
[ -f "$B/dec_decode.o" ] || { echo "run-decode-test: no $B/dec_decode.o: build the skeleton first" >&2; exit 2; }
objs=$(ls "$B"/*.o | grep -v '/main\.o$')
mkdir -p build/dec
g++ -std=c++17 -O1 -Wall -Wextra -Werror -Isim/include -Isim/generated -Isim/skel -Isim/dec \
    sim/dec/dec_decode_test.cpp $objs -lpthread -latomic -o build/dec/dec-decode-test
build/dec/dec-decode-test "$@"
