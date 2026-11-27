"""Hand-computed sanity cases proving the Python ports of the Monkey C code
behave as the Monkey C source says (derived by reading the .mc, not by
running the ports)."""
import os
import random
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import mc_port
from mc_port import LegacyCalc, NewCalc, f

failures = []


def check(name, cond, detail=""):
    if cond:
        print("ok   ", name)
    else:
        print("FAIL ", name, detail)
        failures.append(name)


def feed(calc, seq):
    """seq items: number = beat, 'G' = gap. Returns list of accept flags."""
    out = []
    for x in seq:
        if x == "G":
            calc.add_gap()
        else:
            out.append(calc.add_beat(float(x)))
    return out


def run(cls, seq, thr=20):
    c = cls(thr)
    acc = feed(c, seq)
    return c, acc, c.compute_result()


# ---- f32 constants -------------------------------------------------------
check("thr 20% is f32(0.2)", LegacyCalc(20).thr == 0.20000000298023224)
check("thr 25% exact 0.25", NewCalc(25).thr == 0.25)

# ---- bubble == sorted ----------------------------------------------------
rng = random.Random(1)
ok = True
for _ in range(500):
    n = rng.randint(1, 11)
    a = [f(rng.uniform(300, 2000)) for _ in range(n)]
    b = list(a)
    mc_port.bubble_prefix(b, n)
    ok &= (b == sorted(a))
check("bubble_prefix == sorted", ok)

for cls in (LegacyCalc, NewCalc):
    nm = cls.__name__
    # A: ten 1000 ms beats -> all accepted, 9 pairs, rmssd 0
    c, acc, r = run(cls, [1000] * 10)
    check(f"{nm} A const", all(acc) and r["validBeats"] == 10
          and c.pair_count == 9 and r["rmssd"] == 0 and r["artifactCount"] == 0)

    # B: alternating 1000/1020 -> every diff +-20 -> rMSSD 20, pNN50 0
    c, acc, r = run(cls, [1000, 1020] * 5)
    check(f"{nm} B alt20", all(acc) and abs(r["rmssd"] - 20.0) < 1e-4
          and r["pnn50"] == 0, str(r))
    # B2: 1000/1060 -> diff 60 > 50 -> every pair is NN50
    c, acc, r = run(cls, [1000, 1060] * 5)
    check(f"{nm} B2 alt60", all(acc) and abs(r["rmssd"] - 60.0) < 1e-4
          and abs(r["pnn50"] - 100.0) < 1e-4, str(r))

    # C: out-of-bounds 250 rejected, breaks pair chain.
    #    beats: 1000 1000 (pair) | 250 rej | 1000 (no pair) 1000 (pair)
    c, acc, r = run(cls, [1000, 1000, 250, 1000, 1000])
    check(f"{nm} C oob", acc == [True, True, False, True, True]
          and c.pair_count == 2 and r["artifactCount"] == 1
          and r["validBeats"] == 4)
    # C2: >2000 also rejected
    c, acc, r = run(cls, [1000, 1000, 2001, 1000])
    check(f"{nm} C2 oob-hi", acc == [True, True, False, True]
          and c.pair_count == 1)

    # D: gap breaks pair chain.  1000 1010 | G | 1000 1010 -> 2 pairs of 10
    c, acc, r = run(cls, [1000, 1010, "G", 1000, 1010])
    check(f"{nm} D gap", all(acc) and c.pair_count == 2
          and abs(r["rmssd"] - 10.0) < 1e-4)

    # E: boundary: 5x1000 then 1250 at thr 25 -> dev == 0.25, NOT > 0.25
    c, acc, r = run(cls, [1000] * 5 + [1250], thr=25)
    check(f"{nm} E boundary thr25 accept", acc[-1] is True and c.pair_count == 5)
    # E2: same at thr 20 -> dev 0.25 > 0.2 -> rejected
    c, acc, r = run(cls, [1000] * 5 + [1250], thr=20)
    check(f"{nm} E2 thr20 reject", acc[-1] is False and r["artifactCount"] == 1)

    # G: second beat jump guard: 1000 -> 1240 ok, 1000 -> 1300 rejected
    c, acc, r = run(cls, [1000, 1240])
    check(f"{nm} G jump .24 accepted", acc == [True, True])
    c, acc, r = run(cls, [1000, 1300])
    check(f"{nm} G jump .30 rejected", acc == [True, False])

    # F: 4 consecutive rejects -> 4th is force-accepted (reseed) without pair
    c, acc, r = run(cls, [1000] * 6 + [1400] * 4 + [1400])
    check(f"{nm} F reseed", acc == [True] * 6 + [False] * 3 + [True, True]
          and r["artifactCount"] == 3 and c.reseeds == 1
          and c.pair_count == 5 + 1, f"{acc} {c.pair_count}")

# ---- NEW-only hand cases -------------------------------------------------
# thr15: jumpCap = min(0.15+0.05, .25) = 0.2 (f32): 1000->1190 ok, ->1210 no
c, acc, r = run(NewCalc, [1000, 1190], thr=15)
check("NEW thr15 jump .19 ok", acc == [True, True])
c, acc, r = run(NewCalc, [1000, 1210], thr=15)
check("NEW thr15 jump .21 reject", acc == [True, False])
# thr25: jumpCap = min(.30,.25) = .25
c, acc, r = run(NewCalc, [1000, 1260], thr=25)
check("NEW thr25 jump .26 reject", acc == [True, False])

# PVC w/ full compensatory pause after 6 stable beats
# 700: devMed .3 > medTol .2 ; smoothStep false (jump .3>.25; predErr .3>.24)
# -> rejected, lastRejectedShort = 700 < 1000*(1-.1)=900 -> true.
# 1300: (1300-1000)/1000 = .3 > .1 -> rejected by compensatory guard.
# 1000: accepted (no pair as prev not clean)
c, acc, r = run(NewCalc, [1000] * 6 + [700, 1300, 1000])
check("NEW PVC+pause both rejected", acc == [True] * 6 + [False, False, True]
      and c.pair_count == 5 and r["rmssd"] == 0, f"{acc}")

# 700 then 1200: legacy accepts the 1200 (dev exactly 0.2, not > 0.2) and then
# pairs it with the next beat (leak); NEW guard (.2 > .1) rejects it.
cl, accl, rl = run(LegacyCalc, [1000] * 6 + [700, 1200, 1000])
cn, accn, rn = run(NewCalc, [1000] * 6 + [700, 1200, 1000])
check("LEGACY leaks 1200 after 700", accl == [True] * 6 + [False, True, True]
      and cl.pair_count == 6 and abs(rl["rmssd"] - (200.0**2 / 6) ** 0.5) < .01,
      f"{accl} {cl.pair_count} {rl['rmssd']}")
check("NEW rejects 1200 after 700", accn == [True] * 6 + [False, False, True]
      and rn["rmssd"] == 0.0, f"{accn} {rn['rmssd']}")

# NEW gap clears flags: after a gap a 700 beat is judged with prev_clean False
c = NewCalc(20)
feed(c, [1000] * 6)
c.add_gap()
check("NEW gap flags", not c.prev_clean and not c.prev2_clean
      and not c.last_rej_short)

print()
if failures:
    print("FAILURES:", failures)
    sys.exit(1)
print("all port tests passed")
