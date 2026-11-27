# TrueHRV Architecture

## 1. High-Level Flow

```mermaid
flowchart LR
    S["External Strap\n(ANT+ 120 / BLE 0x180D)"] --> SM["SensorManager\n(Auto Lock, No Wrist OHR)"]
    SM -->|"RR (ms) + Gaps"| MV["MeasureView\n(Morning or Orthostatic)"]
    MV -->|"Live RR"| FIT["FitRecorder\n(Fields 0..12)"]
    MV -->|"Result"| QV["QuestionnaireView\n(1-5 Scores + 8 Tags)"]
    QV -->|"DailyRecord"| BE["BaselineEngine\n(7d vs 60d SWC)"]
    BE -->|"Advice"| HS["HistoryStore\n(75d Storage)"]
    BE -->|"Summary"| SV["SummaryView\n(3 or 4 Pages)"]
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
    RECORDING --> QUESTIONNAIRE: Morning mode complete
    STAND_UP --> STANDING: 15s stand transition elapsed (Peak HR captured)
    STANDING --> QUESTIONNAIRE: Standing phase complete
    QUESTIONNAIRE --> SUMMARY: Save DailyRecord, FIT & sync Intervals.icu
```

## 3. Sensor Protocol Details

- **No Internal OHR Fallback:** `Toybox.Sensor` is intentionally never imported or called. This guarantees every reading reflects true beat-to-beat intervals from an external strap.
- **ANT+ (`AntHrmReceiver.mc`):** Opens a passive receive-only `Ant.GenericChannel` on ANT+ network (`deviceType = 120`, `radioFrequency = 57`, `messagePeriod = 8070`). Beat interval ticks (`1/1024 s`) wrap at `65536`; Page `4` is used to recover single missed beats (`beatDelta == 2`), while larger drops emit `onAntBeatGap()` so successive-difference pairs are never fabricated.
- **BLE (`BleHrmReceiver.mc`):** Registers GATT Heart Rate Service `0x180D` with `0x2A37` + CCCD `0x2902`, uses a single-flight GATT write guard (`_gattBusy`), decodes 8/16-bit HR and `1/1024 s` RR arrays, and aborts with `STATUS_ERROR_NO_RR` after 5 consecutive packets lacking the bit-4 RR flag.

## 4. HRV4Training Signal & Baseline Engine

1. **Artifact Rejection (`HrvCalculator.mc`):**
   - Rejects non-physiological intervals outside `[300, 2000]` ms.
   - Compares each beat against the median of a 5-beat sliding window; deviations above the configured threshold (`15% / 20% / 25%`) are flagged as artifacts.
   - Adjacent beat jumps `> 25%` are also rejected as isolated ectopics; any rejected beat or radio gap breaks the adjacent pair chain for `rMSSD` and `pNN50`.
2. **Baseline Classification (`BaselineEngine.mc`):**
   - Filters baseline-eligible records via `isBaselineEligible(r)`: excludes readings with `rmssd <= 0`, `artPct > 10%`, `TAG_SICK`, or `TAG_INJURY` from the 7-day rolling mean, 60-day HRV/RHR mean/SD/SWC, and `daysCollected` (including today's record when ineligible).
   - Computes 7-day rolling mean of `ln(rMSSD)` (`baseline7d`, tracking sample count in `BaselineStatus.count7`) and 60-day normal range (`mean60d +/- 0.5 * max(sd60d, 0.08)`).
   - Requires at least `MIN_7D_SAMPLES = 3` eligible records in the 7-day window (`status.count7 >= 3`) before 7-day downward trend rules (`RED`/`AMBER` `TREND_DROP`) can trigger; with fewer samples, evaluation falls through to acute drop, elevated RHR, orthostatic, fatigue, and green rules.
   - Evaluates daily readiness (`BUILDING` < 4 eligible days, `GREEN`, `AMBER`, `RED`) incorporating acute drops, 7-day downward trends, elevated RHR (`> mean + 1.5*SD`), Orthostatic `ΔHR`, high fatigue + poor sleep, and today's `TAG_SICK` / `TAG_INJURY` safety overrides (minimum `AMBER`, or `RED` for `TAG_SICK` with low HRV or elevated RHR once `daysCollected >= 4`).
   - Computes athlete-relative `BaselineStatus.score` once calibrated (`daysCollected >= 4`: `clamp(5.0 + 2.5 * (todayLn - mean60d) / effSd, 1.0, 10.0)`), falling back to the absolute `(lnRmssd - 1.5) * 2` formula while `BUILDING`. `QuestionnaireDelegate.finalizeAndOpenSummary` assigns `status.score` to both `DailyRecord.score` and `HrvMeasurementResult.score` before `HistoryStore.saveRecord` and `FitRecorder.finishAndSave` so the summary ring, glance, history, FIT `hrv_score`, and Intervals.icu `readiness` stay consistent (previously stored records keep their original absolute score).
   - Computes display-only interpretation fields on `BaselineStatus`: `rangePos` (`-1` below `swcLow`, `0` within or while `BUILDING`, `+1` above `swcHigh`), 7-day coefficient of variation `cv7` / `cv7Valid` (`100 * SD / mean` of eligible 7-day `ln(rMSSD)` when `count7 >= 4`), and the 60-day baseline-eligible orthostatic `dHr` mean (`orthoDhrMean60d` / `orthoCount60d`, displayed on the Orthostatic summary page when `>= 5`). These do not alter advice codes or thresholds.
   - `SummaryView` presents 3 pages for morning readings (Main with normal-range position label, Session Details, Context showing CV 7d, `rMSSD/RR %`, 7d/60d RHR, and baseline days) and a 4th Orthostatic page when applicable.

## 5. Connect IQ Memory & Glance Isolation

- `TrueHrvGlanceView` (`source/ui/GlanceView.mc`) and `TrueHrvApp.getGlanceView()` carry the `(:glance)` annotation.
- `GlanceView` reads `"hrv_history_v1"` directly from `Toybox.Application.Storage` and uses no foreground modules (`Theme`, `HistoryStore`, `BaselineEngine`) or foreground string resources, keeping Glance memory footprint minimal across all devices.
- `LicenseManager.ensureTrialStarted()` is invoked in `getInitialView()` (not `onStart()`) so Glance launches never touch foreground-only modules.
