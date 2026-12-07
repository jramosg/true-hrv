# H10 ECG Probe

Standalone Garmin Connect IQ BLE diagnostic app to test on real watch hardware whether Garmin's BLE stack negotiates an ATT MTU larger than 23 bytes with the Polar H10 PMD service (`FB005C80` / `FB005C81` / `FB005C82`) for 130 Hz raw ECG streaming alongside standard HRS (`0x180D` / `0x2A37`).

- **Independent App UUID:** `c8e41b2a-7f3d-4e91-b502-8d4a6c91e307` (sideloading does not overwrite TrueHRV).
- **Minimal permissions:** `BluetoothLowEnergy` only.

## Build

```bash
./research/ecg-probe/build.sh fenix7pro
```

Pass any device ID listed in `manifest.xml` (for example `fenix847mm`, `fr965`, `fr265`, `epix2pro47mm`, `venu3`). By default it uses `CONNECTIQ_KEY`, then the repository's `developer_key.der`, or `research/ecg-probe/developer_key.der`.

## Sideload via USB

1. Copy `research/ecg-probe/bin/H10EcgProbe-<device>.prg` into `GARMIN/APPS/` on the watch (e.g. `GARMIN/APPS/H10Probe.prg`).
2. *(Optional)* Create an empty file `GARMIN/APPS/LOGS/H10Probe.txt` (matching the `.prg` basename) to capture `System.println` diagnostics (`CP_READ`, `DESC_WR`, `START_WR`, `CP_IND`, `ECG_PKT` headers, and `freeMemory`).
3. Wear a wet Polar H10 and ensure it is not connected over BLE to a phone app (Polar Beat/Flow) or native watch sensors.
4. Open **H10 ECG Probe** on the watch (`START` retries).

## Reading the Screen

- **`SZ: 229B (229..229)` (green) + `~130Hz` + live teal waveform:** Watch firmware negotiates a large ATT MTU with Polar H10; raw ECG streaming in Connect IQ is viable.
- **`SZ: 20B (20..20)` (yellow) or `STALL@...` / `WR FAIL` (red):** Connect IQ / watch BLE stack truncates or rejects PMD ECG frames at the 20-byte default MTU limit.
