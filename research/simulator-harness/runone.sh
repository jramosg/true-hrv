#!/usr/bin/env bash
# Run a single (:test) function in the Connect IQ simulator with a wall-clock timeout.
# Usage: CIQ_SDK=/path/to/sdk ./runone.sh <prg> <test_name> <outfile> [polls_x2s] [device]
set -euo pipefail
resolve_sdk() {
    if [[ -n "${CIQ_SDK:-}" ]]; then
        echo "$CIQ_SDK"
        return 0
    fi
    local base latest
    for base in \
        "$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks" \
        "$HOME/.Garmin/ConnectIQ/Sdks"; do
        if [[ -d "$base" ]]; then
            latest="$(ls -1d "$base"/connectiq-sdk-* 2>/dev/null | sort -V | tail -n 1 || true)"
            if [[ -n "$latest" ]]; then
                echo "$latest"
                return 0
            fi
        fi
    done
    return 1
}
SDK="$(resolve_sdk || true)"
if [[ -z "$SDK" || ! -x "$SDK/bin/monkeydo" ]]; then
    echo "ERROR: Connect IQ SDK not found. Set CIQ_SDK=/path/to/connectiq-sdk" >&2
    exit 1
fi
DEV="${5:-fenix7pro}"
"$SDK/bin/monkeydo" "$1" "$DEV" -t "$2" > "$3" 2>&1 &
PID=$!
for _ in $(seq 1 "${4:-45}"); do sleep 2; kill -0 "$PID" 2>/dev/null || break; done
kill -0 "$PID" 2>/dev/null && { echo "TIMEOUT $1 $2"; kill "$PID" 2>/dev/null || true; }
grep -E "^CALIB|PASSED|FAILED|rror|atchdog|oo long|Exception" "$3" | head -5 || true
