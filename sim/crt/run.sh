#!/bin/bash
# Verilator tests of the enlarged Game Gear CRT / VGA output (target/pocket/gg_crt.sv)
set -eo pipefail
cd "$(dirname "$0")"
verilator --binary --timing -j 0 -O3 -Wno-fatal --top-module tb --Mdir obj_dir tb.sv ../../target/pocket/gg_crt.sv >build.log 2>&1 || { cat build.log; exit 1; }
# size  video_type  wide  start_phase
for cfg in "0 0 0 100000" "1 0 0 700000" "1 0 1 33" "2 2 0 33" "2 0 1 400000" "3 0 0 900000" "4 0 0 5000" \
           "4 2 0 250000" "1 5 0 600000" "4 9 1 120000" "3 3 1 800000"; do
    set -- $cfg
    ./obj_dir/Vtb +size=$1 +vt=$2 +wide=$3 +phase=$4 | grep -v '^- ' || { echo "FAIL: $cfg"; exit 1; }
done
echo PASS
