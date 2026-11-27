# Readiness Engine Calibration (`engine-calibration/`)

Monte Carlo simulation scripts quantifying the stationary false-alarm rate ($H_0$) and the sensitivity/latency trade-off of `source/hrv/BaselineEngine.mc` against simplified candidate rules. Both scripts dynamically load `ref_baseline_evaluate` and `make_daily_record` from `tests/verify_project.py` (the 1:1 Python mirror verified against `BaselineEngine.mc`).

## Scripts

- `h0_false_alarms.py`: simulates a stationary athlete with no true physiological shift over 200 days $\times$ 200 trials per setting (counting days 31+ after calibration and rolling 60-day window warm-up) across day-to-day $\text{SD}(\ln\text{rMSSD}) \in \{0.08, 0.12, 0.18\}$, $\text{AR}(1)$ autocorrelation $\phi \in \{0.0, 0.3, 0.5\}$, and 30% random missingness.
- `rule_tradeoff.py`: compares 4 readiness decision rules over 150 trials per cell ($\text{SD} = 0.12$, $\phi = 0.3$, 70 stationary pre-days followed by a 5-day shift of $-0.5$, $-1.0$, $-1.5$, or $-2.0\,\text{SD}$):
  - `V0`: current `BaselineEngine.evaluate` (all rules active: `SEVERE_DROP`, `ACUTE_DROP`, `TREND_DROP`, `ELEVATED_RHR`, etc.).
  - `V1`: two-consecutive-day confirmation.
  - `V2`: 7-day rolling mean vs $\pm 0.5 / -1.0\,\text{SD}$ SWC band.
  - `V3`: single-day thresholds widened to $-1.0\,\text{SD}$ (`AMBER`) and $-1.5\,\text{SD}$ (`RED`).

## Requirements

- Python 3.9+ standard library only (`collections`, `importlib`, `math`, `os`, `random`, `sys`).

## Exact Commands & Runtime Estimates

Run from the repository root (pass the repo root explicitly as `argv[1]`, or omit it to auto-resolve relative to the script; or run `make -C research engine-calibration`):

```bash
# 1. Stationary H0 false-alarm simulation (~1.5 s)
python3 -B research/engine-calibration/h0_false_alarms.py .

# 2. False-alarm vs step-drop detection & latency trade-off (~1.5 s)
python3 -B research/engine-calibration/rule_tradeoff.py .
```

## Expected Outputs (`results/`)

Deterministic seeds reproduce the committed reference tables byte-for-byte:

- `results/h0_output.txt`: under stationary noise ($\text{SD}=0.12$, $\phi=0.3$), `V0` emits ~58.2% `GREEN`, ~22.2% `AMBER`, and ~19.7% `RED` (driven primarily by single-day `SEVERE_DROP` at $-1\,\text{SD}$ and `ACUTE_DROP` at $-0.5\,\text{SD}$).
- `results/tradeoff_output.txt`: `V0` achieves the highest 2-day detection sensitivity (91.3% for a $-1.0\,\text{SD}$ drop, mean latency 1.39 d) at the cost of 35.7% $H_0$ non-green days (18.2% `RED`), vs lower false-alarm rates and ~1.9–2.6 d latency for `V1`–`V3`.
