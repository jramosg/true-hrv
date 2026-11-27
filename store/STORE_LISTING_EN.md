# TrueHRV — Connect IQ Store Listing (English)

Version: 1.0.1 · Type: Watch App · Languages: English, Spanish

---

## App name

TrueHRV

## Short tagline (≤ 80 chars)

Morning HRV & orthostatic test from your chest strap. No wrist guesswork.

## Description

**TrueHRV turns your Garmin watch and a chest strap into a daily HRV check.**
Wear the strap, press START, and get a clear Green / Amber / Red readiness
call in about a minute.

TrueHRV never reads the optical sensor on your wrist. Every number comes
from real beat-to-beat (RR) intervals sent by an external ANT+ or Bluetooth
LE strap. If no strap is found, the app waits for one. It does not fall back
to wrist data.

### Two test protocols

- **Morning HRV** — a single supine reading of 60, 90, 120 or 180 seconds.
- **Guided Orthostatic Test** — Supine → 15 s Stand-up → Standing. The watch
  vibrates at each phase change. Each phase is 90 s or 120 s. It records
  supine and standing rMSSD, heart rate, peak heart rate after standing and
  the heart-rate change (ΔHR).

An optional 6-breaths-per-minute guide and a 0 / 10 / 15 s stabilization
warm-up are available in settings.

### Direct strap support (ANT+ and BLE)

Connects straight to the strap, with no phone needed during the test:

- Polar H10, Polar H9, Polar Verity Sense
- Garmin HRM-Pro family, Garmin HRM-Dual
- Wahoo TICKR
- Other straps that broadcast standard ANT+ Heart Rate or the Bluetooth LE
  Heart Rate Service **and include RR intervals**

Choose Auto (ANT+ and BLE), ANT+ only, or BLE only. TrueHRV remembers your
strap and can forget it from the menu.

> **Warning — armbands that send BPM only.** Some devices, such as the COROS
> HRM armband, send heart rate without RR intervals. HRV cannot be computed
> from BPM alone. TrueHRV detects this and shows "No RR Intervals!" instead
> of a made-up number. Use a strap that transmits RR.

### Clean signal, honest numbers

- Rejects beats outside 30–200 bpm, beats that deviate from a local median
  (Strict 15% / Normal 20% / Lenient 25%) and isolated ectopic-style jumps.
- Rejected beats and radio gaps are never bridged, so no fake beat-to-beat
  differences enter rMSSD.
- Reports rMSSD, ln(rMSSD), SDNN, pNN50, resting HR, artifact percentage and
  a Good / Fair / Poor signal-quality rating.

### Personal baseline, not a population average

- **60-day normal range (SWC):** mean ± 0.5 SD of your own ln(rMSSD).
- **7-day rolling baseline** compared against that range.
- Needs 4+ valid days to leave the BUILDING stage.
- Elevated resting HR, 7-day downward trends and orthostatic ΔHR feed
  into the advice.

| Result | Watch text | Meaning |
|---|---|---|
| Green | PROCEED | Train as planned |
| Amber | REDUCE | Opt for low intensity |
| Red | REST | Prioritize rest and recovery |

### 60-second check-in

After each test, rate sleep, fatigue, soreness, stress and physical
readiness (1–5), then add any of **8 lifestyle tags**: Alcohol, Travel,
Sick / Unwell, Hard Session Yesterday, Late Meal, Late Caffeine,
Injury / Pain, Menstrual Cycle. The Sick and Injury tags make the advice
more cautious.

### Your data, your files

- **FIT activity** saved to Garmin Connect (can be switched off), with
  **up to 13 custom fields (0–12)**: rMSSD, ln(rMSSD), HRV score, resting HR,
  SDNN, pNN50, artifacts, readiness, beat-to-beat RR stream, and for the
  orthostatic test stand rMSSD, stand HR, peak HR and ΔHR.
- **Direct Intervals.icu Wellness sync** from the watch: HRV (rMSSD), SDNN,
  resting HR, readiness, sleep, fatigue, soreness, stress and a comment
  with your tags. Uses your own API key. Unsynced days are sent in batch
  from the menu.
- No account, no analytics, no ads, no developer server.
- Glance shows your latest status. History and trend screens on the watch.

### Compatible watches

Many Garmin watches with Connect IQ 3.2.0 or newer, including Forerunner
(70, 165, 170, 245, 255, 265, 570, 745, 945, 955, 965, 970), fēnix 6 / 7 / 8
/ 9 / E, Epix 2, Enduro, MARQ, Descent, D2, Approach, Venu, Vivoactive 5 / 6
and Instinct AMOLED models. High-resolution AMOLED launcher icons are
included. Check the device list on this page for your exact model.

### Disclaimer

TrueHRV is a wellness and training tool. It is **not a medical device** and
does not diagnose, treat or prevent any condition. Do not use it to make
medical decisions. If you feel unwell, have chest pain, dizziness or fainting
on standing, or an abnormal heart rhythm, stop and consult a healthcare
professional. Be careful standing up fast if you are prone to dizziness.

TrueHRV is an independent app. It is not affiliated with, endorsed by or
sponsored by Garmin, Polar, Wahoo, COROS or Intervals.icu. All product and
company names are trademarks of their respective owners and are used only to
describe compatibility.

---

## What's New in v1.0.1

- Activities now save as Generic sport (SPORT_GENERIC) FIT files for wider
  Garmin Connect compatibility.
- Measurement duration now matches your setting exactly.
- Batch Intervals.icu sync: send all unsynced days in one pass from the
  menu.
- High-resolution icons for AMOLED watches.
- More robust artifact filtering and sensor handling, including recovery
  from sustained heart-rate shifts and radio gaps.

## Keywords / tags

HRV, rMSSD, heart rate variability, readiness, recovery, orthostatic test,
morning HRV, chest strap, Polar H10, ANT+, Bluetooth, Intervals.icu,
training load, baseline

## Support

Contact: jonurnieta@gmail.com
Privacy policy: https://jramosg.github.io/true-hrv/en/privacy/ (also `PRIVACY.md`)
