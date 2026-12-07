#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$ROOT_DIR/../.." && pwd)"
SDK_ROOT="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks"
DEVICE="${1:-fenix7pro}"
OUT_DIR="$ROOT_DIR/bin"

if [[ -n "${CONNECTIQ_KEY:-}" ]]; then
    KEY_FILE="$CONNECTIQ_KEY"
elif [[ -f "$REPO_ROOT/developer_key.der" ]]; then
    KEY_FILE="$REPO_ROOT/developer_key.der"
else
    KEY_FILE="$ROOT_DIR/developer_key.der"
fi

SDK_DIR="${CONNECTIQ_SDK:-$(ls -1d "$SDK_ROOT"/connectiq-sdk-mac-* 2>/dev/null | sort -V | tail -n 1 || true)}"
if [[ -z "$SDK_DIR" || ! -x "$SDK_DIR/bin/monkeyc" ]]; then
    echo "ERROR: Connect IQ SDK not found in $SDK_ROOT" >&2
    exit 1
fi

if [[ ! -f "$KEY_FILE" ]]; then
    echo "ERROR: Developer key not found: $KEY_FILE" >&2
    echo "Generate one with OpenSSL:" >&2
    echo "  openssl genrsa -out /tmp/developer_key.pem 4096" >&2
    echo "  openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/developer_key.pem -out \"$REPO_ROOT/developer_key.der\" -nocrypt" >&2
    echo "  rm -f /tmp/developer_key.pem" >&2
    exit 1
fi

mkdir -p "$OUT_DIR"
PRG_PATH="$OUT_DIR/H10EcgProbe-${DEVICE}.prg"

echo "Compiling H10EcgProbe for '$DEVICE' with $SDK_DIR ..."
"$SDK_DIR/bin/monkeyc" \
    -d "$DEVICE" \
    -f "$ROOT_DIR/monkey.jungle" \
    -o "$PRG_PATH" \
    -y "$KEY_FILE" \
    -l 2 \
    -w

echo "OK: $PRG_PATH"
