import json, statistics as st, sys
res = json.load(open(sys.argv[1] if len(sys.argv) > 1 else 'results_var.json'))
FIL = sys.argv[2].split(',') if len(sys.argv) > 2 else ['legacy', 'new', 'vA', 'vB', 'vC', 'vD']
def grp(sc):
    if sc.startswith('rsa_'): return 'RSA plausible' if '[plaus]' in sc else 'RSA extreme'
    if sc.startswith(('lowhrv','LH_','LATE_LH')): return 'low HRV'
    if sc.startswith(('verylow','VL_','LATE_VL')): return 'very low HRV'
    if sc.startswith(('K_burst4','K_burst6')): return 'burst>=4'
    if sc.startswith(('K_','mixed','LATE_K')): return 'artifact kinds'
    if sc.startswith('start'): return 'first 10 beats'
    if sc.startswith('gap'): return 'post-gap'
    if sc.startswith('ortho'): return 'orthostatic'
    if sc.startswith('legit'): return 'legit fast'
    return 'other'
G = {}
for sc in res: G.setdefault(grp(sc), []).append(sc)
def m(xs):
    xs = [x for x in xs if x is not None]; return st.fmean(xs) if xs else float('nan')
for thr in (15, 20, 25):
    print(f"\n=== thr {thr}% ===  columns: " + "  ".join(f"{f:>7s}" for f in FIL))
    for metric, label in (('fr', 'clean false-reject %'), ('poor_c', 'clean runs POOR (count)'), ('det_ev', 'artifact event detection %'), ('leak10', 'trials rMSSD>+10% (count)'), ('absA', 'mean |rMSSD bias| contaminated %')):
        print(f"-- {label}")
        for g, scs in sorted(G.items()):
            vals = []
            for f in FIL:
                xs = []
                for sc in scs:
                    for t in res[sc]:
                        x = t[f"{f}|{thr}"]
                        if metric == 'absA':
                            if 'bias_a' in x: xs.append(abs(x['bias_a']))
                        elif metric in x: xs.append(x[metric])
                v = (sum(xs) if metric in ('poor_c', 'leak10') else m(xs))
                vals.append(v)
            print(f"   {g:16s} " + "  ".join(f"{v:7.1f}" if v == v else "      -" for v in vals))
