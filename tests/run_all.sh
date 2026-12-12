#!/usr/bin/env bash
# Runs the full check: import, smoke run of the main scene, then every tests/*_test.gd script,
# tests/validate_data.gd and the benchmark, tests/bench.gd, whose timings are printed. Exits
# non-zero if anything fails, or if Godot prints a script error or warning anywhere in the output.
set -uo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
# Hard limit per command, in seconds. A script error stops a test before it calls quit(),
# which would otherwise leave Godot idling forever.
TIMEOUT="${TEST_TIMEOUT:-120}"
FAILED=0
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

# Lines that mean something went wrong even when the exit code is 0.
BAD_OUTPUT='SCRIPT ERROR|Parse Error|^ERROR:|^WARNING:|^ *at: '

# run LABEL REQUIRED_MARKER CMD...  (REQUIRED_MARKER: text that must appear in the output, or "")
run() {
	local label="$1" marker="$2"; shift 2
	timeout --kill-after=5 "$TIMEOUT" "$@" >"$LOG" 2>&1
	local code=$?
	if [ "$code" -eq 124 ] || [ "$code" -eq 137 ]; then
		echo "FAIL  $label (timed out after ${TIMEOUT}s)"
		tail -30 "$LOG"
		FAILED=1
	elif [ "$code" -ne 0 ]; then
		echo "FAIL  $label (exit code $code)"
		tail -30 "$LOG"
		FAILED=1
	elif grep -Eq "$BAD_OUTPUT" "$LOG"; then
		echo "FAIL  $label (errors or warnings in output)"
		grep -E -A2 "$BAD_OUTPUT" "$LOG" | head -20
		FAILED=1
	elif [ -n "$marker" ] && ! grep -q "$marker" "$LOG"; then
		echo "FAIL  $label (never printed $marker)"
		tail -30 "$LOG"
		FAILED=1
	else
		echo "ok    $label"
	fi
}

run "import" "" "$GODOT" --headless --path . --import
run "smoke run" "" "$GODOT" --headless --path . --quit-after 120

# Test scripts must finish through TestUtils.finish(), which prints [PASS].
for script in tests/*_test.gd tests/validate_data.gd; do
	[ -f "$script" ] || continue
	run "$script" "[PASS]" "$GODOT" --headless --path . --script "$script"
done

# Last, so the timings are not skewed by imports; its numbers are worth seeing on a pass too.
run "tests/bench.gd" "[PASS]" "$GODOT" --headless --path . --script tests/bench.gd
grep '^bench' "$LOG" | sed 's/^/      /'

if [ "$FAILED" -ne 0 ]; then
	echo "RESULT: FAIL"
	exit 1
fi
echo "RESULT: PASS"
