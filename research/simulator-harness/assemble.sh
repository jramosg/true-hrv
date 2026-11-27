#!/usr/bin/env bash
# Assemble throwaway projects proj-<dev>-<variant> from COPIES.
#   variants: new    = final filter    (source/hrv/HrvCalculator.mc)
#             prev   = filter before the MAD_WIDEN_MIN_FRAC gate
#                      (variants/prev_HrvCalculator.mc)
#             legacy = legacy 5-beat median filter
#                      (variants/legacy_HrvCalculator.mc)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$HERE/../.." && pwd)"
DEVICES="${DEVICES:-fenix7pro fr245}"

if [[ ! -f "$HERE/Sequences.mc" ]]; then
    python3 -B -I "$HERE/gen_sequences.py" >/dev/null
fi

for dev in $DEVICES; do
    for v in new prev legacy; do
        D="$HERE/proj-$dev-$v"
        rm -rf "$D"
        mkdir -p "$D"
        cp -R "$HERE/shell/." "$D/"
        python3 -B -c '
import pathlib, sys
p = pathlib.Path(sys.argv[1])
p.write_text(p.read_text().replace("<iq:product id=\"fenix7pro\"/>", f"<iq:product id=\"{sys.argv[2]}\"/>"))
' "$D/manifest.xml" "$dev"
        cp "$REPO_ROOT/source/models/HrvModels.mc" "$D/source/HrvModels.mc"
        cp "$HERE/Sequences.mc" "$D/source/Sequences.mc"
    done
    cp "$REPO_ROOT/source/hrv/HrvCalculator.mc" "$HERE/proj-$dev-new/source/HrvCalculator.mc"
    cp "$HERE/variants/prev_HrvCalculator.mc" "$HERE/proj-$dev-prev/source/HrvCalculator.mc"
    cp "$HERE/variants/legacy_HrvCalculator.mc" "$HERE/proj-$dev-legacy/source/HrvCalculator.mc"
done
echo "assembled projects for: $DEVICES"
