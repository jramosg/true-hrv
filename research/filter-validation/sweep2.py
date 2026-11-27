"""Premature-beat sweep, 3 filters. Single injected beat (no pause) of relative
deviation d (1% grid) vs local mean; acceptance probability -> d50 / d05."""
import json, multiprocessing as mp, os, random, sys
sys.dont_write_bytecode = True
os.environ.setdefault("PYTHONDONTWRITEBYTECODE", "1")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen
from mc_port import LegacyCalc, NewCalc
from mc_port_patched import PatchedCalc
CLS = {"legacy": LegacyCalc, "new": NewCalc, "patched": PatchedCalc}
BASES = ["normal", "highrsa", "lowhrv", "verylow"]
DEVS = [round(0.10 + 0.01 * i, 3) for i in range(0, 41)]   # 10..50 %
POS = {"steady": 60, "start4": 4, "start7": 7, "gap": 60}
N = 10 if os.environ.get("FAST") == "1" else 80

def feed(cls, thr, rr, gap_before):
    c = cls(thr); acc = []
    for i, x in enumerate(rr):
        if i == gap_before: c.add_gap()
        acc.append(c.add_beat(x))
    return acc, c

def job(args):
    where, base = args
    pos = POS[where]; gap = pos if where == "gap" else None
    series = []
    for seed in range(N):
        rng = random.Random(f"sw2:{base}:{seed}")
        series.append(gen.base_series(rng, base)[0])
    out = {}
    madfrac = []
    for seed in range(N):                    # fraction of trials with widening active
        _, c = feed(PatchedCalc, 20, series[seed][:pos], None)
        madfrac.append(float(c._winMad / c._winMed) if c._winMed > 0 else 0.0)
    out["_madfrac"] = madfrac
    for thr in (15, 20, 25):
        for d in DEVS:
            tot = {k: 0 for k in CLS}
            for seed in range(N):
                clean = series[seed]
                seg = clean[max(0, pos - 2):pos + 1]
                ref = sum(seg) / len(seg)
                rr = list(clean[:pos + 4]); rr[pos] = (1 - d) * ref
                for k, cls in CLS.items():
                    acc, _ = feed(cls, thr, rr, gap)
                    tot[k] += acc[pos]
            out[f"{thr}|{d}"] = {k: v / N for k, v in tot.items()}
    return f"{where}|{base}", out

if __name__ == "__main__":
    outpath = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "sweep2.json")
    jobs = [(w, b) for w in POS for b in BASES]
    res = {}
    with mp.Pool(max(1, (os.cpu_count() or 4) - 1)) as p:
        for k, v in p.imap_unordered(job, jobs): res[k] = v
    with open(outpath, "w") as fh:
        json.dump(res, fh)
    print(f"done -> {outpath}")
