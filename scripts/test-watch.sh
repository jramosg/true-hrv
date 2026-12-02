#!/usr/bin/env bash
# Run the on-VM unit tests in the Connect IQ simulator, on one or more devices:
#
#   ./scripts/test-watch.sh                 # fenix7pro and fr245
#   ./scripts/test-watch.sh fenix7pro       # one device
#
# They execute real Monkey C on the same virtual machine the watches use:
#   source/tests/ParityTest.mc  the real HrvCalculator.mc and BaselineEngine.mc
#                               against what the Python engine computes for the
#                               same inputs (every accept/reject decision, every
#                               metric); runs on every device
#   source/tests/CloudHookTest.mc  60000 calls of the Cloud.go hooks must not
#                               grow the heap (the stub on the 128 KB watches,
#                               the unlinked client elsewhere); runs everywhere
#   source/cloud/CloudTest.mc   the cloud client (RR encoder, payload, queue),
#                               checked against bytes from the Python codec; it
#                               only exists where the cloud code does, so it is
#                               skipped on fr245, fenix6, fenix6s and enduro
# After changing the engine, regenerate the data:
#   (cd backend && uv run python tools/watch_golden.py)
#
# Needs macOS and the SDK (the simulator is a GUI app). The simulator is
# started if it is not running and stopped again afterwards.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SDK_ROOT="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks"
KEY_FILE="${CONNECTIQ_KEY:-$ROOT_DIR/developer_key.der}"
if [[ $# -gt 0 ]]; then DEVICES=("$@"); else DEVICES=(fenix7pro fr245); fi
# A run that never answers is not a pass: it is reported as a timeout (exit 3).
TEST_TIMEOUT="${TEST_TIMEOUT:-240}"

SDK_DIR="${CONNECTIQ_SDK:-$(ls -1d "$SDK_ROOT"/connectiq-sdk-mac-* 2>/dev/null | sort -V | tail -n 1)}"
if [[ -z "$SDK_DIR" || ! -d "$SDK_DIR/bin" ]]; then
    echo "ERROR: Connect IQ SDK not found in $SDK_ROOT" >&2
    exit 2
fi
if [[ ! -f "$KEY_FILE" ]]; then
    echo "ERROR: developer key not found: $KEY_FILE" >&2
    exit 2
fi

WORK="$(mktemp -d)"
STARTED_SIM=0
cleanup() {
    if [[ "$STARTED_SIM" == "1" ]]; then
        pkill -x simulator 2>/dev/null || true
    fi
    rm -rf "$WORK"
}
trap cleanup EXIT

for DEVICE in "${DEVICES[@]}"; do
    echo "Compiling the tests for $DEVICE ..."
    (cd "$ROOT_DIR" && "$SDK_DIR/bin/monkeyc" -t -d "$DEVICE" -f monkey.jungle \
        -o "$WORK/$DEVICE.prg" -y "$KEY_FILE" -w >"$WORK/$DEVICE.log" 2>&1) || {
        grep -E "ERROR" "$WORK/$DEVICE.log" >&2 || cat "$WORK/$DEVICE.log" >&2
        exit 1
    }
done

if ! lsof -nP -iTCP:1234 -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Starting the simulator ..."
    "$SDK_DIR/bin/connectiq" >/dev/null 2>&1 &
    STARTED_SIM=1
    for _ in $(seq 1 30); do
        lsof -nP -iTCP:1234 -sTCP:LISTEN >/dev/null 2>&1 && break
        sleep 1
    done
    sleep 3
fi

FAILED=0
TIMED_OUT=0
for DEVICE in "${DEVICES[@]}"; do
    echo
    echo "=============================== $DEVICE ==============================="
    # monkeydo exits 1 even when every test passes, so judge by its summary line.
    # Killing monkeydo (a bash wrapper) would leave its java child holding the
    # output open, so the watchdog kills that java process itself.
    OUT="$WORK/$DEVICE.out"
    "$SDK_DIR/bin/monkeydo" "$WORK/$DEVICE.prg" "$DEVICE" -t >"$OUT" 2>&1 &
    RUN_PID=$!
    waited=0
    while kill -0 "$RUN_PID" 2>/dev/null && (( waited < TEST_TIMEOUT )); do
        sleep 1
        waited=$((waited + 1))
    done
    pkill -f "MonkeyDoDeux -f $WORK/$DEVICE.prg" 2>/dev/null || true
    kill "$RUN_PID" 2>/dev/null || true
    wait "$RUN_PID" 2>/dev/null || true
    LOG="$(cat "$OUT")"
    echo "$LOG"
    if grep -q "^PASSED (passed=[1-9][0-9]*, failed=0, errors=0)" <<<"$LOG"; then
        continue
    fi
    FAILED=1
    if grep -qE "^(PASSED|FAILED) \(" <<<"$LOG"; then
        echo "ERROR: the on-VM tests did not pass on $DEVICE" >&2
    else
        echo "TIMEOUT: no result from $DEVICE within ${TEST_TIMEOUT}s" >&2
        TIMED_OUT=1
    fi
done
if [[ "$TIMED_OUT" == "1" ]]; then exit 3; fi
exit "$FAILED"
