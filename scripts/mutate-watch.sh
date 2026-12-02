#!/usr/bin/env bash
# Mutation check for the on-VM parity tests: change one constant or rule in the
# watch's own HrvCalculator.mc / BaselineEngine.mc, run the tests, and see
# whether they notice. A mutation that SURVIVES means the golden data does not
# exercise that behaviour, so the Python engine could drift from the watch
# there without any test failing.
#
#   ./scripts/mutate-watch.sh            # fenix7pro: runs the big data set
#   ./scripts/mutate-watch.sh fr245      # only the small set; detects less
#   MUTATE_ONLY='SWC|severe' ./scripts/mutate-watch.sh   # only labels matching
#
# Source files are restored after every mutation (and on exit).
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEVICE="${1:-fenix7pro}"
cd "$ROOT_DIR" || exit 1

HRV=source/hrv/HrvCalculator.mc
BASE=source/hrv/BaselineEngine.mc
BACKUP="$(mktemp -d)"
cp "$HRV" "$BACKUP/HrvCalculator.mc"
cp "$BASE" "$BACKUP/BaselineEngine.mc"
restore() {
    cp "$BACKUP/HrvCalculator.mc" "$HRV"
    cp "$BACKUP/BaselineEngine.mc" "$BASE"
}
trap 'restore; rm -rf "$BACKUP"' EXIT

# label <TAB> file <TAB> sed expression (applied with -E; must change the file)
mutations() { cat <<'EOF'
filter: MIN_RR_MS 300 -> 350	HRV	s/MIN_RR_MS = 300\.0f/MIN_RR_MS = 350.0f/
filter: MAX_RR_MS 2000 -> 1800	HRV	s/MAX_RR_MS = 2000\.0f/MAX_RR_MS = 1800.0f/
filter: MAX_RSA_DEV 0.55 -> 0.40	HRV	s/MAX_RSA_DEV = 0\.55f/MAX_RSA_DEV = 0.40f/
filter: MAX_SLOPE_JUMP 0.32 -> 0.20	HRV	s/MAX_SLOPE_JUMP = 0\.32f/MAX_SLOPE_JUMP = 0.20f/
filter: TREND_DAMP 0.65 -> 0.30	HRV	s/TREND_DAMP = 0\.65f/TREND_DAMP = 0.30f/
filter: HIGH_RSA_MAD_FRAC 0.08 -> 0.20	HRV	s/HIGH_RSA_MAD_FRAC = 0\.08f/HIGH_RSA_MAD_FRAC = 0.20f/
filter: MAD_WIDEN_MIN_FRAC 0.05 -> 0.10	HRV	s/MAD_WIDEN_MIN_FRAC = 0\.05f/MAD_WIDEN_MIN_FRAC = 0.10f/
filter: re-seed after 4 rejects -> 6	HRV	s/_consecutiveRejects >= 4/_consecutiveRejects >= 6/
filter: window of 11 -> 9	HRV	s/WINDOW_SIZE = 11/WINDOW_SIZE = 9/
filter: pNN50 limit 50 -> 40 ms	HRV	s/absFloat\(diff\) > 50\.0f/absFloat(diff) > 40.0f/
filter: compensatory pause 0.5 -> 0.3	HRV	s/0\.5f \* _thresholdFrac/0.3f * _thresholdFrac/g
filter: jump cap ceiling 0.25 -> 0.20	HRV	s/_thresholdFrac \+ 0\.05f, 0\.25f/_thresholdFrac + 0.05f, 0.20f/
filter: pred cap ceiling 0.24 -> 0.15	HRV	s/_thresholdFrac \+ 0\.05f, 0\.24f/_thresholdFrac + 0.05f, 0.15f/
filter: MAD needs 5 beats -> 7	HRV	s/winSize >= 5 \&\& med > 0\.0f/winSize >= 7 \&\& med > 0.0f/
filter: startup window 8 -> 5	HRV	s/winSize < 8 \|\|/winSize < 5 ||/
filter: quality: min valid beats 20 -> 30	HRV	s/validBeats < 20/validBeats < 30/
filter: quality: poor above 10% -> 8%	HRV	s/artPct > 10\.0f/artPct > 8.0f/
filter: quality: fair from 5% -> 3%	HRV	s/artPct >= 5\.0f/artPct >= 3.0f/
filter: live rMSSD needs 5 pairs -> 8	HRV	s/_pairCount < 5/_pairCount < 8/
baseline: 7-day samples floor 3 -> 4	BASE	s/MIN_7D_SAMPLES = 3/MIN_7D_SAMPLES = 4/
baseline: CV samples floor 4 -> 5	BASE	s/MIN_CV_SAMPLES = 4/MIN_CV_SAMPLES = 5/
baseline: confirm gap 3 days -> 2	BASE	s/MAX_CONFIRM_GAP_DAYS = 3/MAX_CONFIRM_GAP_DAYS = 2/
baseline: ortho reference samples 5 -> 8	BASE	s/MIN_ORTHO_REF_SAMPLES = 5/MIN_ORTHO_REF_SAMPLES = 8/
baseline: eligibility artifacts 10% -> 5%	BASE	s/artPct <= 10\.0f/artPct <= 5.0f/
baseline: SD floor 0.08 -> 0.12	BASE	s/status\.sd60d > 0\.08f\) \? status\.sd60d : 0\.08f/status.sd60d > 0.12f) ? status.sd60d : 0.12f/
baseline: RHR SD floor 1.5 -> 3.0	BASE	s/status\.rhrSd60d > 1\.5f\) \? status\.rhrSd60d : 1\.5f/status.rhrSd60d > 3.0f) ? status.rhrSd60d : 3.0f/
baseline: SWC width 0.5 -> 0.7 SD	BASE	s/\(0\.5f \* effSd\)/(0.7f * effSd)/g
baseline: severe drop 1.0 -> 1.5 SD	BASE	s/\(1\.0f \* effSd\)/(1.5f * effSd)/
baseline: calibrated from day 4 -> 6	BASE	s/status\.daysCollected >= 4\) \{/status.daysCollected >= 6) {/
baseline: relative score slope 2.5 -> 3.0	BASE	s/5\.0f \+ \(2\.5f \* z\)/5.0f + (3.0f * z)/
baseline: elevated RHR 1.5 -> 2.5 SD	BASE	s/1\.5f \* effRhrSd/2.5f * effRhrSd/
baseline: severe drop needs 7 days -> 10	BASE	s/confirmedSevere \&\& status\.daysCollected >= 7/confirmedSevere \&\& status.daysCollected >= 10/
baseline: ortho red 28 -> 20 bpm	BASE	s/dHr >= 28\.0f/dHr >= 20.0f/
baseline: ortho amber 25 -> 20 bpm	BASE	s/dHr >= 25\.0f/dHr >= 20.0f/
baseline: fatigue rule 4 -> 5	BASE	s/fatigue >= 4/fatigue >= 5/
baseline: sleep rule <=2 -> <=1	BASE	s/sleep <= 2/sleep <= 1/
baseline: sick safety net needs 4 days -> 6	BASE	s/isSick \&\& \(status\.daysCollected >= 4/isSick \&\& (status.daysCollected >= 6/
EOF
}

total=0; survived=0; unchanged=0; inconclusive=0
printf "%-48s %s\n" "mutation" "result"
while IFS=$'\t' read -r label which expr; do
    [[ -z "$label" ]] && continue
    [[ -n "${MUTATE_ONLY:-}" && ! "$label" =~ $MUTATE_ONLY ]] && continue
    file="$HRV"; [[ "$which" == "BASE" ]] && file="$BASE"
    restore
    sed -E -i '' "$expr" "$file"
    if cmp -s "$file" "$BACKUP/$(basename "$file")"; then
        printf "%-48s %s\n" "$label" "NO-OP (pattern did not match)"
        unchanged=$((unchanged + 1))
        continue
    fi
    total=$((total + 1))
    TEST_TIMEOUT=120 ./scripts/test-watch.sh "$DEVICE" >/dev/null 2>&1
    case $? in
        0)
            printf "%-48s %s\n" "$label" "SURVIVED  <- not covered by the golden data"
            survived=$((survived + 1)) ;;
        3)
            printf "%-48s %s\n" "$label" "TIMEOUT   <- inconclusive: the run hung, rerun this one"
            inconclusive=$((inconclusive + 1))
            pkill -x simulator 2>/dev/null; sleep 2 ;;
        *)
            printf "%-48s %s\n" "$label" "detected" ;;
    esac
done < <(mutations)

restore
echo
echo "$total mutations run: $((total - survived - inconclusive)) detected, $survived survived, $inconclusive inconclusive (timeout), $unchanged did not apply"
[[ "$survived" == "0" && "$unchanged" == "0" && "$inconclusive" == "0" ]]
