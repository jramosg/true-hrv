#!/usr/bin/env bash
# Build all variants with unit tests and run them in the Connect IQ simulator.
# Environment variables:
#   CIQ_SDK  Path to Connect IQ SDK directory (auto-detected under $HOME if unset)
#   CIQ_KEY  Path to developer signing key (.der) -- REQUIRED, supplied by user
#   DEVICES  Space-separated target list (default: "fenix7pro fr245")
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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
if [[ -z "$SDK" || ! -x "$SDK/bin/monkeyc" ]]; then
    echo "ERROR: Connect IQ SDK not found. Set CIQ_SDK=/path/to/connectiq-sdk" >&2
    exit 1
fi
SDK="$(cd "$SDK" && pwd)"

if [[ -z "${CIQ_KEY:-}" || ! -f "$CIQ_KEY" ]]; then
    echo "ERROR: Developer signing key required. Set CIQ_KEY=/path/to/developer_key.der" >&2
    echo "See research/README.md for openssl commands to generate a throwaway key." >&2
    exit 1
fi
CIQ_KEY="$(cd "$(dirname "$CIQ_KEY")" && pwd)/$(basename "$CIQ_KEY")"

export DEVICES="${DEVICES:-fenix7pro fr245}"
cd "$HERE"
python3 -B -I gen_sequences.py >/dev/null
./assemble.sh
for dev in $DEVICES; do
    for v in new prev legacy; do
        (cd "proj-$dev-$v" && "$SDK/bin/monkeyc" -t -d "$dev" -f monkey.jungle \
            -o "../ValSim-$dev-$v.prg" -y "$CIQ_KEY" -l 2 -w)
    done
done

# The simulator can wedge (monkeydo hangs, simulator at ~80% CPU) after a
# long test run, so every run starts from a freshly launched simulator.
restart_sim() {
    pkill -f "ConnectIQ.app/Contents/MacOS/simulator" 2>/dev/null || true
    pkill -f MonkeyDoDeux 2>/dev/null || true
    sleep 3
    if [[ -d "$SDK/bin/ConnectIQ.app" ]]; then
        open -a "$SDK/bin/ConnectIQ.app"
    else
        "$SDK/bin/simulator" >/dev/null 2>&1 &
    fi
    sleep 12
}

run_tests() { # dev prg out ; retries because monkeydo occasionally hangs
    local tries
    for tries in 1 2 3; do
        restart_sim
        "$SDK/bin/monkeydo" "$2" "$1" -t > "$3" 2>&1 &
        local PID=$!
        for _ in $(seq 1 75); do
            sleep 2
            kill -0 "$PID" 2>/dev/null || break
        done
        if kill -0 "$PID" 2>/dev/null; then
            echo "monkeydo hung on $2 (try $tries); retrying"
            kill "$PID" 2>/dev/null || true
            pkill -f "MonkeyDoDeux -f $2" 2>/dev/null || true
            sleep 3
        else
            grep -q "^PASSED" "$3" && return 0
        fi
    done
    return 1
}

for dev in $DEVICES; do
    for v in new prev legacy; do
        run_tests "$dev" "ValSim-$dev-$v.prg" "out-$dev-$v.raw" \
            || echo "FAILED to run $dev $v"
        grep -E "^(VALSIM\||VALSIMBITS\||VALMEM\|)" "out-$dev-$v.raw" \
            > "sim-$dev-$v.txt" || true
        echo "$dev $v: $(grep -E 'PASSED|FAILED|ERROR|Error|Exception' \
            "out-$dev-$v.raw" | tr '\n' ' ')"
    done
done
python3 -B -I compare.py > /dev/null && echo "compare_report.txt written"
