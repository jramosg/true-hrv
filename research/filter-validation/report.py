"""Aggregate results.json -> tables + regression list.
Usage: python3 -I report.py results_f32.json"""
import json
import os
import statistics as st
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
THRS = (15, 20, 25)


def mean(xs):
    xs = [x for x in xs if x is not None]
    return st.fmean(xs) if xs else None


def agg(trials, key):
    ms = [t[key] for t in trials]
    g = lambda k: [m[k] for m in ms if k in m]
    a = {}
    a["fr_mean"] = mean(g("fr"))
    a["fr_max"] = max(g("fr"))
    a["biasc_mean"] = mean(g("bias_c"))
    a["biasc_abs"] = mean([abs(x) for x in g("bias_c")])
    a["biasc_worst"] = max(g("bias_c"), key=abs)
    a["poor_c"] = sum(g("poor_c"))
    a["fairplus_c"] = sum(g("fairplus_c"))
    a["maxrun_max"] = max(g("maxrun"))
    a["first10_mean"] = mean(g("first10"))
    if g("trans_rej"):
        a["trans_rej_mean"] = mean(g("trans_rej"))
        a["trans_rej_max"] = max(g("trans_rej"))
        a["trans_run_max"] = max(g("trans_run"))
    if g("det_ev") and any(x is not None for x in g("det_ev")):
        de = [x for x in g("det_ev") if x is not None]
        db = [x for x in g("det_beat") if x is not None]
        a["det_ev_mean"] = mean(de)
        a["det_ev_min"] = min(de)
        a["det_beat_mean"] = mean(db)
        a["frn_mean"] = mean(g("fr_n"))
        a["frn_max"] = max(g("fr_n"))
        a["biasa_mean"] = mean(g("bias_a"))
        a["biasa_abs"] = mean([abs(x) for x in g("bias_a")])
        a["biasa_max"] = max(g("bias_a"))
        a["biasa_min"] = min(g("bias_a"))
        a["artpct_a"] = mean(g("artpct_a"))
        a["poor_a"] = sum(g("poor_a"))
        a["leak10"] = sum(g("leak10"))
        a["silent10"] = sum(g("silent10"))
        a["leaked_beats"] = mean(g("leaked_beats"))
    return a


# (metric, worse-if-new-greater?, epsilon)
CHECKS = [
    ("fr_mean", True, 0.05), ("fr_max", True, 1.0),
    ("biasc_abs", True, 0.3), ("poor_c", True, 0.5),
    ("first10_mean", True, 0.05), ("trans_rej_mean", True, 0.1),
    ("det_ev_mean", False, 0.5), ("det_beat_mean", False, 0.5),
    ("frn_mean", True, 0.05),
    ("biasa_abs", True, 0.5), ("biasa_max", True, 1.0),
    ("leak10", True, 0.5), ("silent10", True, 0.5),
]
# material = bigger deltas
MATERIAL = {"fr_mean": 0.5, "fr_max": 5.0, "biasc_abs": 2.0, "poor_c": 1.5,
            "first10_mean": 0.3, "trans_rej_mean": 0.5, "det_ev_mean": 3.0,
            "det_beat_mean": 3.0, "frn_mean": 0.5, "biasa_abs": 2.0,
            "biasa_max": 5.0, "leak10": 1.5, "silent10": 1.5}


def fmt(x, nd=1):
    return "-" if x is None else f"{x:.{nd}f}"


def main():
    fn = sys.argv[1] if len(sys.argv) > 1 else "results_f32.json"
    res = json.load(open(os.path.join(HERE, fn)))
    A = {}
    for sc, trials in res.items():
        for thr in THRS:
            for f in ("legacy", "new"):
                A[(sc, thr, f)] = agg(trials, f"{f}|{thr}")
    json.dump({f"{k[0]}|{k[1]}|{k[2]}": v for k, v in A.items()},
              open(os.path.join(HERE, "agg_" + fn), "w"), indent=1)

    lines = []
    for thr in THRS:
        lines.append(f"\n## thr={thr}%  (L=legacy N=new; mean / worst)\n")
        lines.append("| scenario | FR% L | FR% N | FRmax L/N | biasC% L | "
                     "biasC% N | poorC L/N | det% L | det% N | biasA% L "
                     "(max) | biasA% N (max) | leak>10 L/N | silent L/N | "
                     "poorA L/N |")
        lines.append("|" + "---|" * 14)
        for sc in res:
            L, N = A[(sc, thr, "legacy")], A[(sc, thr, "new")]
            lines.append(
                f"| {sc} | {fmt(L['fr_mean'],2)} | {fmt(N['fr_mean'],2)} | "
                f"{fmt(L['fr_max'])}/{fmt(N['fr_max'])} | "
                f"{fmt(L['biasc_mean'])} | {fmt(N['biasc_mean'])} | "
                f"{L['poor_c']}/{N['poor_c']} | "
                f"{fmt(L.get('det_ev_mean'))} | {fmt(N.get('det_ev_mean'))} | "
                f"{fmt(L.get('biasa_mean'))} ({fmt(L.get('biasa_max'))}) | "
                f"{fmt(N.get('biasa_mean'))} ({fmt(N.get('biasa_max'))}) | "
                f"{L.get('leak10','-')}/{N.get('leak10','-')} | "
                f"{L.get('silent10','-')}/{N.get('silent10','-')} | "
                f"{L.get('poor_a','-')}/{N.get('poor_a','-')} |")
    open(os.path.join(HERE, "report_tables.md"), "w").write("\n".join(lines))

    # regressions
    reg_any, reg_mat = [], []
    for sc in res:
        for thr in THRS:
            L, N = A[(sc, thr, "legacy")], A[(sc, thr, "new")]
            for m, greater_worse, eps in CHECKS:
                if m not in L or L[m] is None or N.get(m) is None:
                    continue
                d = (N[m] - L[m]) if greater_worse else (L[m] - N[m])
                if d > eps:
                    reg_any.append((sc, thr, m, L[m], N[m], d))
                    if d > MATERIAL[m]:
                        reg_mat.append((sc, thr, m, L[m], N[m], d))
    out = ["# NEW worse than LEGACY (any > epsilon)\n",
           "scenario | thr | metric | legacy | new | delta"]
    for r in reg_any:
        out.append(f"{r[0]} | {r[1]} | {r[2]} | {r[3]:.2f} | {r[4]:.2f} | "
                   f"{r[5]:.2f}")
    out.append("\n# MATERIAL regressions\n")
    for r in reg_mat:
        out.append(f"{r[0]} | {r[1]} | {r[2]} | {r[3]:.2f} | {r[4]:.2f} | "
                   f"{r[5]:.2f}")
    open(os.path.join(HERE, "report_regressions.md"), "w").write("\n".join(out))
    print(f"{len(reg_any)} regressions (any), {len(reg_mat)} material")
    # leaks
    leaks = []
    for sc in res:
        for thr in THRS:
            for f in ("legacy", "new"):
                a = A[(sc, thr, f)]
                if a.get("leak10"):
                    leaks.append((sc, thr, f, a["leak10"], a["silent10"],
                                  a["biasa_max"]))
    open(os.path.join(HERE, "report_leaks.md"), "w").write(
        "scenario|thr|filter|n trials bias>10%|silent (not POOR)|max bias%\n"
        + "\n".join("|".join(str(round(x, 1)) if isinstance(x, float) else
                             str(x) for x in l) for l in leaks))


if __name__ == "__main__":
    main()
