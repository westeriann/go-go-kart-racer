#!/usr/bin/env bash
# Runs the whole test suite in parallel parts. Usage: tools/run_tests.sh <godot> [log dir]
G="$1"; OUT="${2:-export/testlogs}"; mkdir -p "$OUT"; rm -f "$OUT"/unit_*.log "$OUT"/ai_*.log
part() { "$G" --audio-driver Dummy --headless --path . --fixed-fps 60 --script res://tests/test_runner.gd -- "$@" > "$OUT/$(echo "$*" | tr ' ' '_').log" 2>&1; }
part unit 0 4 & part unit 1 4 & part unit 2 4 & part unit 3 4 & part ai 1 & part ai 3 & wait
grep -hE "^  FAIL|SCRIPT ERROR|did not finish" -A1 "$OUT"/*.log
grep -h "^Results" "$OUT"/*.log
awk '/^Results/ {p+=$2; f+=$4} END {print "TOTAL: " p " passed, " f " failed"}' "$OUT"/*.log
