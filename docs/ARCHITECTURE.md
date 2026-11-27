# TrueHRV Architecture

## 1. High-Level Flow

```mermaid
flowchart LR
    S["External Strap\n(ANT+ 120 / BLE 0x180D)"] --> SM["SensorManager\n(Auto Lock, No Wrist OHR)"]
    SM -->|"RR (ms) + Gaps"| MV["MeasureView\n(Morning or Orthostatic)"]
    MV -->|"Live RR + Save on End"| FIT["FitRecorder\n(Fields 0..12)"]
    MV -->|"Provisional Eval"| BE["BaselineEngine\n(7d vs 60d SWC)"]
    MV -->|"Result + fitSaved"| QV["QuestionnaireView\n(1-5 Scores + 8 Tags)"]
    QV -->|"Final DailyRecord"| BE
    BE -->|"Advice"| HS["HistoryStore\n(75d Storage)"]
    BE -->|"Summary"| SV["SummaryView\n(3 or 4 Pages)"]
    HS -->|"Tag Insights & 14d Consistency"| IE["InsightsEngine\n(Pure Functions)"]
    HS <-->|"PUT & GET /wellness"| IC["IntervalsSync\n(Intervals.icu API)"]
```

## 2. Measurement & Orthostatic State Machine

```mermaid
stateDiagram-v2
    [*] --> SEARCHING: Start ANT+ / BLE
    SEARCHING --> ERROR_NO_RR: BLE 5 packets without RR
    SEARCHING --> WARMUP: First RR received (warmup > 0)
    SEARCHING --> RECORDING: First RR received (warmup = 0)
    WARMUP --> RECORDING: Warmup timer elapsed
    RECORDING --> STAND_UP: Ortho mode & supine complete (add FIT lap)
    RECORDING --> QUESTIONNAIRE: Morning complete (provisional eval & save FIT)
    STAND_UP --> STANDING: 15s stand transition elapsed (Peak HR captured)
    STANDING --> QUESTIONNAIRE: Standing complete (provisional eval & save FIT)
    QUESTIONNAIRE --> SUMMARY: Final eval with tags, save DailyRecord & sync Intervals.icu
```

## 3. Sensor Protocol Details

- **No Internal OHR Fallback:** `Toybox.Sensor` is intentionally never imported or called. This guarantees every reading reflects true beat-to-beat intervals from an external strap.
- **ANT+ (`AntHrmReceiver.mc`):** Opens a passive receive-only `Ant.GenericChannel` on ANT+ network (`deviceType = 120`, `radioFrequency = 57`, `messagePeriod = 8070`). Beat interval ticks (`1/1024 s`) wrap at `65536`; Page `4` is used to recover single missed beats (`beatDelta == 2`), while larger drops emit `onAntBeatGap()` so successive-difference pairs are never fabricated.
- **BLE (`BleHrmReceiver.mc`):** Registers GATT Heart Rate Service `0x180D` with `0x2A37` + CCCD `0x2902`, uses a single-flight GATT write guard (`_gattBusy`), decodes 8/16-bit HR and `1/1024 s` RR arrays, and aborts with `STATUS_ERROR_NO_RR` after 5 consecutive packets lacking the bit-4 RR flag.

## 4. HRV4Training Signal & Baseline Engine

1. **Artifact Rejection (`HrvCalculator.mc`):**
   - Rejects non-physiological intervals outside `[300, 2000]` ms.
   - Tracks an 11-beat sliding window of accepted intervals, computing its local median and MAD so the deviation envelope adapts to smooth high-amplitude respiratory sinus arrhythmia (including 6 breaths/min guided breathing) up to a hard `55%` cap while remaining tight at low HRV around the configured threshold (`15% / 20% / 25%`).
   - Guards continuous beat pairs with an adjacent jump cap (`min(threshold + 5%, 25%)`) relaxed up to `32%` only along a smooth damped linear trend (`pred = prev + 0.65 * (prev - prev2)`), rejects compensatory-pause rebounds immediately following a rejected premature beat, and re-seeds the window after 4 consecutive physiological rejections; any rejected beat or radio gap breaks the adjacent pair chain for `rMSSD` and `pNN50`.
   - The tolerance is widened only if window MAD/median >= 5% (`MAD_WIDEN_MIN_FRAC`). Known trade-off (synthetic data and simulator, no recorded RR yet): with normal or high RSA the effective rejection boundary can lie a few percentage points above the configured threshold, and sustained level shifts can briefly alternate accept/reject (a few beats).
2. **Baseline Classification (`BaselineEngine.mc`):**
   - Filters baseline-eligible records via `isBaselineEligible(r)`: excludes readings with `rmssd <= 0`, `artPct > 10%`, `TAG_SICK`, or `TAG_INJURY` from the 7-day rolling mean, 60-day HRV/RHR mean/SD/SWC, and `daysCollected` (including today's record when ineligible).
   - Computes 7-day rolling mean of `ln(rMSSD)` (`baseline7d`, tracking sample count in `BaselineStatus.count7`) and 60-day normal range (`mean60d +/- 0.5 * max(sd60d, 0.08)`).
   - Requires at least `MIN_7D_SAMPLES = 3` eligible records in the 7-day window (`status.count7 >= 3`) before 7-day downward trend rules (`RED`/`AMBER` `TREND_DROP`) can trigger; with fewer samples, evaluation falls through to acute drop, elevated RHR, orthostatic, fatigue, and green rules.
   - Applies a two-day confirmation to the single-day HRV rules: a drop on one day only raises the advice if the previous eligible measurement (at most `MAX_CONFIRM_GAP_DAYS = 3` days old) was low as well. `RED`/`SEVERE_DROP` needs today and the previous day below `severeLow` (`mean60d - 1.0 * effSd`) with `daysCollected >= 7`; `AMBER`/`ACUTE_DROP` needs either today below `severeLow` or today and the previous day below `swcLow`. A single mildly low day stays `GREEN`, and the summary still shows `Below normal range`. The 7-day trend rules, the orthostatic rules, the elevated-RHR rule and the Sick/Injury overrides are not affected.
   - Evaluates daily readiness (`BUILDING` < 4 eligible days, `GREEN`, `AMBER`, `RED`) incorporating acute drops, 7-day downward trends, elevated RHR (`> mean + 1.5*SD`), Orthostatic `ΔHR`, high fatigue + poor sleep, and today's `TAG_SICK` / `TAG_INJURY` safety overrides (minimum `AMBER`, or `RED` for `TAG_SICK` with low HRV or elevated RHR once `daysCollected >= 4`).
   - Computes athlete-relative `BaselineStatus.score` once calibrated (`daysCollected >= 4`: `clamp(5.0 + 2.5 * (todayLn - mean60d) / effSd, 1.0, 10.0)`), falling back to the absolute `(lnRmssd - 1.5) * 2` formula while `BUILDING`. At the end of measurement (after the `QUALITY_POOR` discard gate, before opening `QuestionnaireView`), `MeasureView.finishMeasurement` builds a provisional `DailyRecord` via `HrvModels.DailyRecord.fromResult(result, now)` (tags = 0, no subjective scores), evaluates `BaselineEngine.evaluate`, sets `result.score = status.score`, and immediately closes and saves the FIT activity via `FitRecorder.finishAndSave(result, status.adviceCode)` so the FIT session duration and RR chart exclude check-in time. `QuestionnaireDelegate.finalizeAndOpenSummary` then builds the final `DailyRecord` via `HrvModels.DailyRecord.fromResult`, attaches the subjective check-in scores and tags, re-evaluates `BaselineEngine.evaluate`, assigns `status.score` to both `DailyRecord.score` and `HrvMeasurementResult.score`, saves to `HistoryStore`, and passes `fitSaved` to `SummaryView` (previously stored records keep their original absolute score). Because the FIT file is finalized before check-in, the FIT `readiness` field (field 7) stores the provisional (tag-less) advice, whereas the saved `DailyRecord`, `SummaryView`, glance, and Intervals.icu reflect the final advice including check-in scores and lifestyle tags.
   - Computes display-only interpretation fields on `BaselineStatus`: `rangePos` (`-1` below `swcLow`, `0` within or while `BUILDING`, `+1` above `swcHigh`), 7-day coefficient of variation `cv7` / `cv7Valid` (`100 * SD / mean` of eligible 7-day `ln(rMSSD)` when `count7 >= 4`), and the 60-day baseline-eligible orthostatic `dHr` mean (`orthoDhrMean60d` / `orthoCount60d`, displayed on the Orthostatic summary page when `>= 5`). These do not alter advice codes or thresholds.
   - `SummaryView` presents 3 pages for morning readings (Main with normal-range position label, Session Details, Context showing CV 7d, `rMSSD/RR %`, 7d/60d RHR, and baseline days) and a 4th Orthostatic page when applicable.

3. **Personal Tag Insights & Consistency (`InsightsEngine.mc`):**
   - `computeTagInsights(history)` evaluates each lifestyle tag except `TAG_SICK` and `TAG_INJURY` across records passing `BaselineEngine.isBaselineEligible(r)` (valid signal, not Sick/Injury), splitting into tagged vs untagged days without per-record allocations. Requires `>= 3` tagged and `>= 10` untagged days, computes `effectPct = (exp(meanLnTagged - meanLnUntagged) - 1) * 100`, flags `lowSample` when `nTagged < 6`, and sorts descending by `|effectPct|`. Rendered in `InsightsView` / `InsightsDelegate` (opened via `SELECT`/tap on `TrendsView`, returning via `BACK`).
   - `computeConsistency(history, todayDateKey)` counts unique measured calendar days in the last 14 and 7 days from `DailyRecord.date` (`YYYY-MM-DD`) keys using integer civil-date arithmetic and a 14-bit bitmask (no extra storage or heap allocations), coloring the `HomeView` consistency line amber when `< 5` of the last 7 days have a reading.

## 5. Connect IQ Memory & Glance Isolation

- `TrueHrvGlanceView` (`source/ui/GlanceView.mc`) and `TrueHrvApp.getGlanceView()` carry the `(:glance)` annotation.
- `GlanceView` reads `"hrv_history_v1"` directly from `Toybox.Application.Storage` and uses no foreground modules (`Theme`, `HistoryStore`, `BaselineEngine`, `InsightsEngine`) or foreground string resources, keeping Glance memory footprint minimal across all devices.
- `LicenseManager.ensureTrialStarted()` is invoked in `getInitialView()` (not `onStart()`) so Glance launches never touch foreground-only modules.
