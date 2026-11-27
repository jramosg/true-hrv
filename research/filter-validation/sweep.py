"""Controlled sensitivity sweep: single injected beat of relative deviation d
at a fixed position -> acceptance probability LEGACY vs NEW (and of the
compensatory-pause beat for mode 'short').
modes: short (premature + full compensatory pause), short_nopause, long."""
import json, multiprocessing as mp, os, random, sys
sys.dont_write_bytecode = True
os.environ.setdefault("PYTHONDONTWRITEBYTECODE", "1")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gen
from mc_port import LegacyCalc, NewCalc

BASES = ["normal", "highrsa", "lowhrv", "verylow"]
DEVS = [round(0.10 + 0.04*i, 3) for i in range(0, 14)]  # .10 .. .62
POS = {"steady": 60, "start4": 4, "start7": 7, "gap": 60}
N = 10 if os.environ.get("FAST") == "1" else 30

def feed(cls, thr, rr, gap_before):
    c = cls(thr); acc = []
    for i, x in enumerate(rr):
        if i == gap_before:
            c.add_gap()
        acc.append(c.add_beat(x))
    return acc

def job(args):
    where, mode, base = args
    pos = POS[where]
    gap = pos if where == "gap" else None
    cache = {}
    out = {}
    for seed in range(N):
        rng = random.Random(f"sw:{base}:{seed}")
        cache[seed], _ = gen.base_series(rng, base)
    for thr in (15, 20, 25):
        for d in DEVS:
            tot = [0, 0, 0, 0]
            for seed in range(N):
                clean = cache[seed]
                ref = sum(clean[max(0, pos-2):pos+1]) / len(clean[max(0, pos-2):pos+1])
                rr = list(clean[:pos+6])
                if mode.startswith("short"):
                    a = (1-d)*ref
                    rr[pos] = a
                    if mode == "short":
                        rr[pos+1] = clean[pos] + clean[pos+1] - a
                else:
                    rr[pos] = (1+d)*ref
                aL = feed(LegacyCalc, thr, rr, gap)
                aN = feed(NewCalc, thr, rr, gap)
                tot[0] += aL[pos]; tot[1] += aN[pos]
                tot[2] += aL[pos+1]; tot[3] += aN[pos+1]
            out[f"{thr}|{d}"] = [t/N for t in tot]
    return f"{where}|{mode}|{base}", out

if __name__ == "__main__":
    outpath = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "sweep.json")
    jobs = [(w, m, b) for w in POS for m in ("short", "short_nopause", "long")
            for b in BASES]
    res = {}
    with mp.Pool(max(1, (os.cpu_count() or 4) - 1)) as p:
        for k, v in p.imap_unordered(job, jobs):
            res[k] = v
    with open(outpath, "w") as fh:
        json.dump(res, fh)
    print(f"done -> {outpath}")
