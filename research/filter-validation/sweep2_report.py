"""Format sweep2.json into the effective rejection boundary table (d50 / d05).
Usage: python3 -B sweep2_report.py [sweep2.json]"""
import json, os, sys
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "sweep2.json")
d = json.load(open(path))
DEVS = [round(0.10 + 0.01 * i, 3) for i in range(41)]


def cross(ys, target):
    for i in range(len(ys) - 1):
        if ys[i] >= target >= ys[i + 1]:
            if ys[i] == ys[i + 1]:
                return DEVS[i] * 100.0
            return (DEVS[i] + (DEVS[i + 1] - DEVS[i]) * (ys[i] - target) / (ys[i] - ys[i + 1])) * 100.0
    return (DEVS[0] if ys[0] < target else DEVS[-1]) * 100.0


print("Effective rejection boundary for a single premature beat: deviation (% of local RR) at which acceptance probability falls to 50% (d50) / 5% (d05).")
print("Offset = d50 - user threshold (percentage points).  legacy / prev-NEW / PATCHED")
for where in ("steady", "start4", "start7", "gap"):
    print(f"\n[{where}]")
    for base in ("normal", "lowhrv", "highrsa", "verylow"):
        cell = d[f"{where}|{base}"]
        mf = cell.get("_madfrac", [])
        widen_pct = round(100.0 * sum(1 for x in mf if x >= 0.05) / len(mf)) if mf else 0
        for thr in (15, 20, 25):
            c50 = [cross([cell[f"{thr}|{x}"][k] for x in DEVS], 0.50) for k in ("legacy", "new", "patched")]
            c05 = [cross([cell[f"{thr}|{x}"][k] for x in DEVS], 0.05) for k in ("legacy", "new", "patched")]
            s50 = " / ".join(f"{v:4.1f}" for v in c50)
            soff = " / ".join(f"{v - thr:+4.1f}" for v in c50)
            s05 = " / ".join(f"{v:4.1f}" for v in c05)
            extra = f"   [MAD>=5% (widening active) in {widen_pct}% of trials]" if thr == 20 else ""
            print(f"  {base:8s} thr{thr}: d50 {s50}  (offset {soff})   d05 {s05}{extra}")
