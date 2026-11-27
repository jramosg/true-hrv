"""H0 calibration of BaselineEngine: stationary athlete, NO real change.
Counts how often the readiness engine emits AMBER/RED purely by chance.
Uses the Python mirror of BaselineEngine from tests/verify_project.py (1:1 with the .mc).
Usage: python3 -B h0_false_alarms.py [path to repo root]"""
import collections, importlib.util, math, os, random, sys
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
root = sys.argv[1] if len(sys.argv) > 1 else os.path.abspath(os.path.join(HERE, "..", ".."))
spec = importlib.util.spec_from_file_location("vp", os.path.join(root, "tests", "verify_project.py"))
vp = importlib.util.module_from_spec(spec); spec.loader.exec_module(vp)
DAY = 86400

def simulate(sd_ln, sd_rhr, phi, n_days, seed, mean_ln=4.0, mean_rhr=52.0, skip_prob=0.0):
    rnd = random.Random(seed)
    hist = []; out = collections.Counter(); reasons = collections.Counter()
    e_ln = e_rhr = 0.0
    t0 = 1_700_000_000
    counted = 0
    for d in range(n_days):
        # AR(1) noise with stationary SD = sd_ln
        e_ln = phi * e_ln + math.sqrt(1 - phi * phi) * rnd.gauss(0, sd_ln)
        e_rhr = phi * e_rhr + math.sqrt(1 - phi * phi) * rnd.gauss(0, sd_rhr)
        if rnd.random() < skip_prob:
            continue
        ts = t0 + d * DAY
        rec = vp.make_daily_record(f"d{d:04d}", ts, mean_ln + e_ln, rhr=mean_rhr + e_rhr)
        st = vp.ref_baseline_evaluate(rec, hist)
        hist.append(rec)
        if len(hist) > 75:           # watch keeps 75 records
            hist = hist[-75:]
        if d >= 30:                  # after calibration and a 60d window has filled a bit
            out[st["advice"]] += 1; reasons[st["reason"]] += 1; counted += 1
    return out, reasons, counted

print("H0: stationary athlete, 200 days per trial, 200 trials per setting; days 31+ counted\n")
print(f"{'sd_ln':>6} {'phi':>5} {'skip':>5} | {'GREEN%':>7} {'AMBER%':>7} {'RED%':>6} | top non-green reasons")
for sd_ln, phi, skip in [(0.08,0.0,0.0),(0.12,0.0,0.0),(0.12,0.3,0.0),(0.12,0.5,0.0),(0.18,0.3,0.0),(0.12,0.3,0.3)]:
    tot = collections.Counter(); rs = collections.Counter(); n = 0
    for s in range(200):
        o, r, c = simulate(sd_ln, 1.8, phi, 200, 1000 + s, skip_prob=skip)
        tot.update(o); rs.update(r); n += c
    g = 100 * tot["GREEN"] / n; a = 100 * tot["AMBER"] / n; rd = 100 * tot["RED"] / n
    top = ", ".join(f"{k} {100*v/n:.1f}%" for k, v in rs.most_common(6) if k not in ("NORMAL",))
    print(f"{sd_ln:6.2f} {phi:5.1f} {skip:5.1f} | {g:7.1f} {a:7.1f} {rd:6.1f} | {top}")
