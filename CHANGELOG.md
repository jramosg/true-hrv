# Changelog

All notable changes to **TrueHRV** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-11-26

### Added
- **Direct External RR Sensor Acquisition (No Wrist OHR Fallback):**
  - `AntHrmReceiver`: Direct `Toybox.Ant.GenericChannel` HRM (`deviceType 120`) decoding 1/1024s beat timestamps, 16-bit rollover, Page 4 missed-beat recovery, and gap flagging.
  - `BleHrmReceiver`: Direct `Toybox.BluetoothLowEnergy` Heart Rate Service (`0x180D` / `0x2A37`) parser with single-flight CCCD writes and explicit detection/warning for optical bands that omit RR intervals (e.g. COROS HRM armband).
  - `SensorManager`: Auto dual-radio arbitration (`ANT+` & `BLE`) locking onto the first sensor delivering valid RR intervals and remembering preferred sensor ID/name.
- **Measurement Protocols:**
  - **Morning HRV** (configurable 0/10/15s stabilization warmup + 60/90/120s recording, optional 6 breaths/min guided breathing).
  - **Guided Orthostatic Test** (Supine 90/120s -> 15s Stand-up transition capturing Peak HR -> Standing 90/120s, computing Supine vs Standing rMSSD, Delta HR, and Stand/Supine ratio).
- **HRV4Training Analytics Engine:**
  - `HrvCalculator`: Physiological bounds (300-2000ms), sliding-window local median artifact filter (15/20/25%), ectopic jump guard (>25%), `rMSSD`, `ln(rMSSD)`, HRV Score (`1.0-10.0`), `RHR`, `SDNN`, `pNN50`, and Signal Quality classification.
  - `BaselineEngine`: 7-day rolling `ln(rMSSD)` baseline vs 60-day Smallest Worthwhile Change (`mean +/- 0.5*SD`) normal range, RHR elevation check, Orthostatic stress check, and sick-tag override -> Green / Amber / Red / Building daily advice.
- **Morning Check-In & 8 Lifestyle Tags:**
  - Sleep Quality, Fatigue, Soreness, Stress, Physical Readiness (`1-5`) plus 8 toggleable tags (*Alcohol*, *Sick*, *Travel*, *Hard Session*, *Late Meal*, *Late Caffeine*, *Injury*, *Cycle*).
- **Watch UI & Glance:**
  - Responsive layouts for 94 Garmin watch families (Fenix 6/7/8/9, Epix, Enduro, Forerunner, Instinct AMOLED, MARQ, Venu, Vivoactive), EN & ES localizations, 14-day trend chart, scrollable 90-day history, on-watch `Menu2` settings, and isolated `(:glance)` widget view.
- **Export & Integrations:**
  - `FitRecorder`: 13 `FitContributor` developer fields (`0..12`) including live RR chart stream and Orthostatic summary metrics.
  - `IntervalsSync`: Direct `PUT /api/v1/athlete/{id}/wellness/{yyyy-MM-dd}` sync with Basic `API_KEY` auth, subjective scores, Orthostatic summary, and lifestyle tags.
- **Tooling & Verification:**
  - `scripts/build.sh` (device `.prg`, simulator launch, multi-device `.iq` export) and `tests/verify_project.py` automated validation suite.
