# Changelog

All notable changes to **TrueHRV** will be documented in this file.

> **Status: Private Beta** — TrueHRV is currently in private beta on Garmin Connect IQ with developer-only access (not publicly released yet). All pre-release changes are tracked under `[Unreleased]` until the first public release.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.0] - 2026-11-27

### Added
- **Direct External RR Sensor Acquisition (No Wrist OHR Fallback):**
  - `AntHrmReceiver`: Direct `Toybox.Ant.GenericChannel` HRM (`deviceType 120`) decoding 1/1024s beat timestamps, 16-bit rollover, Page 4 missed-beat recovery, and gap flagging.
  - `BleHrmReceiver`: Direct `Toybox.BluetoothLowEnergy` Heart Rate Service (`0x180D` / `0x2A37`) parser with single-flight CCCD writes and explicit detection/warning for optical bands that omit RR intervals (e.g. COROS HRM armband).
  - `SensorManager`: Auto dual-radio arbitration (`ANT+` & `BLE`) locking onto the first sensor delivering valid RR intervals and remembering preferred sensor ID/name.
- **Measurement Protocols:**
  - **Morning HRV** (configurable 0/10/15s stabilization warmup + 60/90/120/180s recording, optional 6 breaths/min guided breathing) in Connect IQ settings (`measureDurationSec`) and the on-watch settings menu.
  - **Guided Orthostatic Test** (Supine 90/120s -> 15s Stand-up transition capturing Peak HR -> Standing 90/120s, computing Supine vs Standing rMSSD, Delta HR, and Stand/Supine ratio).
- **HRV4Training Analytics Engine:**
  - `HrvCalculator`: Physiological bounds (300-2000ms), sliding-window local median artifact filter (15/20/25%), ectopic jump guard (>25%), `rMSSD`, `ln(rMSSD)`, HRV Score (`1.0-10.0`), `RHR`, `SDNN`, `pNN50`, and Signal Quality classification.
  - `BaselineEngine`: 7-day rolling `ln(rMSSD)` baseline vs 60-day Smallest Worthwhile Change (`mean +/- 0.5*SD`) normal range, RHR elevation check, Orthostatic stress check, and sick-tag override -> Green / Amber / Red / Building daily advice.
- **Morning Check-In & 8 Lifestyle Tags:**
  - Sleep Quality, Fatigue, Soreness, Stress, Physical Readiness (`1-5`) plus 8 toggleable tags (*Alcohol*, *Sick*, *Travel*, *Hard Session*, *Late Meal*, *Late Caffeine*, *Injury*, *Cycle*).
  - `InsightsEngine` + `InsightsView` / `InsightsDelegate` (opened via `SELECT`/tap on `TrendsView`): computes personal non-causal rMSSD percentage differences on tagged vs untagged baseline-eligible days (excluding *Sick* and *Injury*, requiring `>= 3` tagged and `>= 10` untagged days, sorted by `|effect%|` with a low-sample indicator when `< 6` tagged days), plus a 14-day measurement consistency indicator on `HomeView` (amber below 5 of the last 7 days).
- **Watch UI & Glance:**
  - Responsive layouts for 94 Garmin watch families (Fenix 6/7/8/9, Epix, Enduro, Forerunner, Instinct AMOLED, MARQ, Venu, Vivoactive), EN & ES localizations, 14-day trend chart, scrollable 90-day history, on-watch `Menu2` settings, and isolated `(:glance)` widget view.
  - Native `60x60` supersampled AMOLED launcher icons (`resources-round-360x360`, `390x390`, `416x416`, `454x454`) and upgraded `40x40` MIP icon.
  - Compact positional record serialization (`DailyRecord.toCompact`) and dedicated lightweight `hrv_glance_v1` storage key to prevent Glance out-of-memory crashes.
- **Export & Integrations:**
  - `FitRecorder`: 13 `FitContributor` developer fields (`0..12`) including live RR chart stream and Orthostatic summary metrics.
  - `IntervalsSync`: Direct `PUT /api/v1/athlete/{id}/wellness/{yyyy-MM-dd}` sync with Basic `API_KEY` auth, stable `TrueHRV` comment marker, subjective scores, Orthostatic summary, lifestyle tags, batched upload support in `IntervalsSync.syncNextUnsynced` (capped at 15 records per pass, with `athleteId` sanitization and loop guard), and chunked 75-day history restore (`GET /api/v1/athlete/{id}/wellness?oldest=...&newest=...&fields=...` in five 15-day chunks with automatic per-day `GET /api/v1/athlete/{id}/wellness/{yyyy-MM-dd}` fallback on watches that cannot read root JSON arrays, via "Restore from Intervals" / "Restaurar desde Intervals") that imports only `TrueHRV`-marked days without overwriting local records or importing Garmin overnight HRV.
- **Tooling, Documentation & Store Assets:**
  - `scripts/build.sh` (device `.prg`, simulator launch, multi-device `.iq` export) and `tests/verify_project.py` automated validation suite.
  - Store assets (`store/hero_image_1440x720.jpg`, `store/cover_image_500x500.jpg`, 5 `454x454` screenshots), bilingual `PRIVACY.md`, GitHub Pages `docs/index.html`, `docs/USER_GUIDE.md`, and `store/STORE_LISTING_EN.md` / `ES.md`.

### Changed
- `BaselineEngine` now confirms single-day HRV drops over two days: `RED`/`SEVERE_DROP` needs today and the previous eligible measurement (at most 3 days old) below mean - 1 SD, and `AMBER`/`ACUTE_DROP` needs today below mean - 1 SD or today and the previous day below the normal range; a single mildly low day stays green and is still shown as `Below normal range`. On simulated stationary data this lowers non-green days from 35.7% to 27.5% and red days from 18.2% to 9.3%, at the cost of detecting a real -1 SD drop within two days in 81% of cases instead of 91%. The 7-day trend, orthostatic, elevated-RHR and Sick/Injury rules are unchanged.
- Athlete-relative 1–10 readiness score (`BaselineStatus.score`): once calibrated (`daysCollected >= 4`), `BaselineEngine.evaluate` computes `clamp(5.0 + 2.5 * z, 1.0, 10.0)` from today's `ln(rMSSD)` vs the 60-day baseline and floored SD (falling back to the absolute `(ln(rMSSD) - 1.5) * 2` formula while `BUILDING`). `MeasureView.finishMeasurement` applies the provisional `status.score` before saving the FIT session and `QuestionnaireDelegate.finalizeAndOpenSummary` applies the final `status.score` to both `DailyRecord.score` and `HrvMeasurementResult.score` before saving history so the summary ring, glance, history, FIT `hrv_score`, and Intervals.icu `readiness` agree (older persisted records retain their stored absolute score).
- Richer morning interpretation in `SummaryView` (EN & ES, now 3 pages or 4 for orthostatic tests):
  - Main page displays normal-range position (`BaselineStatus.rangePos`: *Above / Within / Below normal range*) below the advice title when calibrated (display-only, without changing advice rules).
  - New **Context** page (after Session Details, before Orthostatic) displays 7-day `ln(rMSSD)` CV (`BaselineStatus.cv7` / `cv7Valid`, requiring `count7 >= 4`, else `n/a (<4)`), `rMSSD/RR %`, 7-day vs 60-day RHR (`mean +/- SD`), and baseline days collected.
  - Orthostatic page displays today's `dHr` delta vs the 60-day baseline-eligible orthostatic average (`+X vs your avg`) once 5+ eligible orthostatic readings exist in the 60-day window (display-only; advice thresholds unchanged).
- Poor-signal measurements (`QUALITY_POOR`: `<20` valid beats or `>10%` artifacts, including either phase of an orthostatic test) now discard the FIT session and open `PoorSignalView` to prompt a repeat measurement instead of proceeding to the check-in, readiness evaluation, daily history save, or Intervals.icu sync.
- FIT activity sport changed from `SPORT_TRAINING` to `SPORT_GENERIC` so Garmin Connect hides irrelevant strength-training rep/set cards.
- Spanish UI strings updated with full accents and punctuation (`resources-spa/strings/strings.xml`).
- `BaselineEngine` now excludes `QUALITY_POOR` (`>10%` artifacts), `TAG_SICK`, and `TAG_INJURY` days (including today's record) from the 7-day baseline, 60-day HRV/RHR mean/SD/SWC, and `daysCollected` via `isBaselineEligible`, while keeping today's Sick/Injury safety floors (`AMBER`/`RED`).
- Added `BaselineEngine.MIN_7D_SAMPLES = 3` and `HrvModels.BaselineStatus.count7` to track the number of eligible samples in the 7-day window.
- `HrvCalculator` now re-seeds its sliding median window after 4 consecutive physiologically valid rejections so rapid sustained HR shifts do not lock artifact filtering.
- Improved `HrvCalculator` beat-to-beat artifact filter to preserve genuine high-amplitude respiratory sinus arrhythmia (including 6 breaths/min guided breathing) without biasing `rMSSD` or flagging clean sessions as poor quality: expanded the sliding window to 11 beats with MAD-scaled median tolerance, damped linear trend continuity for steep smooth RSA slopes, and compensatory-pause rejection following premature beats, while keeping `15% / 20% / 25%` setting semantics and zero per-beat scratch allocation. The median tolerance is only widened when the window MAD/median is at least 5% (`MAD_WIDEN_MIN_FRAC`), so low-HRV recordings keep the configured threshold. Validated on synthetic RR data and in the Connect IQ simulator, not yet on recorded RR: with normal or high RSA the effective rejection boundary can sit a few points above the setting, so isolated 20-30% outliers are accepted more often than before.
- Removed unused `licenseKey` setting from `resources/settings/settings.xml`.

### Fixed
- Fixed an out-of-memory crash on 128 KB-class watches (Forerunner 245, fēnix 6 / 6S, Enduro; 126,784 B of app heap): the app closed with "Out Of Memory Error" when finishing a measurement once about 23 days were stored (and could not start with a full 75-day history). These watches now keep only the most recent 7 days (`HistoryStore.maxRecords()`), so Insights stays empty and the 60-day normal range is built from those 7 days; every other watch keeps 75 days exactly as before. Days stored by earlier versions are trimmed once at launch (`HistoryStore.trimStoredToCap()`, raw Storage array only; same storage key and format, no migration). The check-in no longer loads the history twice (`HistoryStore.saveRecordInto`) and the Trends screen loads it once (`HistoryStore.recentOf`).
- Fixed FIT duration and Garmin Connect charts including check-in time: `MeasureView.finishMeasurement()` now builds a provisional `DailyRecord` via `HrvModels.DailyRecord.fromResult()`, evaluates a provisional (tag-less) `BaselineStatus`, sets `result.score`, and immediately closes and saves the FIT activity via `FitRecorder.finishAndSave()` at measurement end (after the `QUALITY_POOR` discard gate and before opening `QuestionnaireView`). `QuestionnaireDelegate` no longer holds `FitRecorder` (it receives `fitSaved`, builds the final record via `DailyRecord.fromResult()`, re-evaluates with check-in scores and tags, saves history, and forwards `fitSaved` to `SummaryView`). The FIT `readiness` field reflects provisional pre-check-in advice while watch history, `SummaryView`, and Intervals.icu use the final tagged advice.
- Fixed false 7-day trend-drop alerts (`RED`/`AMBER` `TREND_DROP`) after measurement gaps or illness: `BaselineEngine` now requires `status.count7 >= MIN_7D_SAMPLES` (3 eligible records in the 7-day window) before applying 7-day trend rules, falling through to acute drop, RHR, orthostatic, fatigue, and green rules otherwise.
- Fixed Connect IQ stuck in "Searching..." after accepting Garmin's *"Uses an open connection?"* system prompt: `MeasureView.stopHardware()` now resets `_started = false` so returning via `onShow()` restarts ANT+/BLE scanning and the tick timer cleanly, while active locked recordings are preserved across transient system overlays.
- Added periodic radio recovery (`SensorManager.ensureSearching()` every 12s while searching), BLE `registerProfile` retry safety if `onHide()` interrupts registration, and explicit ANT+ channel release/cleanup on failed `open()` or `MSG_CODE_EVENT_CHANNEL_CLOSED`.
- Masked all ANT+ payload bytes with `& 0xFF`, checked `MSG_ID_RF_EVENT`, cleared beat pairs on search dropouts, and handled `MSG_CODE_EVENT_CHANNEL_CLOSED` channel reopen.
- Raised BLE missing-RR threshold from 5 to 15 packets and prevented `AUTO` mode from showing a terminal BLE error while ANT+ is still searching.
- Stabilized the 3-second double-BACK cancel window in `MeasureView`.
- Recent Readings (`HistoryView` / `HistoryDelegate`): pressing UP at the top of the list now returns to Trends and pressing DOWN at the bottom wraps to Home instead of trapping the user until BACK.
