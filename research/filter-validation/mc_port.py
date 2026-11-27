"""Independent Python ports of the two Monkey C HrvCalculator classes.

LegacyCalc  <- `git show main:source/hrv/HrvCalculator.mc` (legacy 5-beat median filter)
NewCalc     <- pre-gate redesign of `source/hrv/HrvCalculator.mc` (before MAD_WIDEN_MIN_FRAC)

Float32 semantics: Monkey C `Float` is IEEE-754 binary32 and every arithmetic
operation is executed in binary32.  A double-precision +,-,*,/ followed by
rounding to binary32 yields the correctly rounded binary32 result (double has
> 2*24+2 mantissa bits), so rounding after every operator with `f()` below is
bit-exact for the arithmetic.  `Math.sqrt` / `Math.ln` / `Math.round` are
evaluated in double and rounded to binary32 (CIQ may differ in the last ulp;
irrelevant to accept/reject decisions, only touches the displayed rMSSD).

Set `mc_port.F32 = False` to run in double (to measure f32 sensitivity).
"""
import math
import struct

_S = struct.Struct("f")
F32 = True


def f(x):
    if not F32:
        return x
    return _S.unpack(_S.pack(x))[0]


def absf(v):
    return -v if v < 0.0 else v


def minf(a, b):
    return a if a < b else b


QUALITY_GOOD, QUALITY_FAIR, QUALITY_POOR = "GOOD", "FAIR", "POOR"


def classify_quality(art_pct, valid_beats):
    if valid_beats < 20 or art_pct > f(10.0):
        return QUALITY_POOR
    if art_pct >= f(5.0):
        return QUALITY_FAIR
    return QUALITY_GOOD


class _Base:
    """Shared result computation (identical in both Monkey C files)."""

    def get_artifact_pct(self):
        if self.total_beats == 0:
            return 0.0
        return f(f(f(float(self.artifact_count)) * f(100.0))
                 / f(float(self.total_beats)))

    def get_live_rmssd(self):
        if self.pair_count < 5:
            return 0.0
        return f(math.sqrt(f(self.sum_sq_diff / f(float(self.pair_count)))))

    def compute_result(self):
        r = {}
        r["totalBeats"] = self.total_beats
        r["validBeats"] = len(self.clean)
        r["artifactCount"] = self.artifact_count
        r["artifactPct"] = self.get_artifact_pct()
        r["minHr"], r["maxHr"] = self.min_hr, self.max_hr
        r["rmssd"] = 0.0
        r["meanRr"] = 0.0
        r["sdnn"] = 0.0
        r["pnn50"] = 0.0
        if len(self.clean) > 0:
            s = f(0.0)
            for v in self.clean:
                s = f(s + v)
            mean = f(s / f(float(len(self.clean))))
            r["meanRr"] = mean
            if len(self.clean) > 1:
                ssm = f(0.0)
                for v in self.clean:
                    d = f(v - mean)
                    ssm = f(ssm + f(d * d))
                r["sdnn"] = f(math.sqrt(f(ssm / f(float(len(self.clean) - 1)))))
        if self.pair_count > 0:
            r["rmssd"] = f(math.sqrt(f(self.sum_sq_diff
                                       / f(float(self.pair_count)))))
            r["pnn50"] = f(f(f(float(self.nn50_count)) * f(100.0))
                           / f(float(self.pair_count)))
        r["quality"] = classify_quality(r["artifactPct"], r["validBeats"])
        return r


# ---------------------------------------------------------------- LEGACY ----
class LegacyCalc(_Base):
    def __init__(self, threshold_pct):
        self.thr = f(f(float(threshold_pct)) / f(100.0))
        self.reset()

    def reset(self):
        self.clean = []
        self.recent = []
        self.prev_clean = False
        self.consec_rej = 0
        self.sum_sq_diff = f(0.0)
        self.pair_count = 0
        self.nn50_count = 0
        self.total_beats = 0
        self.artifact_count = 0
        self.min_hr = 0
        self.max_hr = 0
        self.last_rr = f(0.0)
        self.reseeds = 0

    @staticmethod
    def _median(window):
        n = len(window)
        srt = sorted(window)  # bubble sort in MC; same result
        if n % 2 == 1:
            return srt[n // 2]
        return f(f(srt[n // 2 - 1] + srt[n // 2]) / f(2.0))

    def add_beat(self, rr):
        rr = f(rr)
        self.total_beats += 1
        if rr < f(300.0) or rr > f(2000.0):
            self.artifact_count += 1
            self.prev_clean = False
            return False

        rejected = False
        if len(self.recent) >= 3:
            med = self._median(self.recent)
            if med > f(0.0):
                dev = f(absf(f(rr - med)) / med)
                if dev > self.thr:
                    rejected = True

        add_pair = False
        diff = f(0.0)
        if (not rejected) and self.prev_clean and len(self.clean) > 0:
            prev = self.clean[-1]
            diff = f(rr - prev)
            if f(absf(diff) / prev) > f(0.25):
                rejected = True
            else:
                add_pair = True

        if rejected:
            self.consec_rej += 1
            if self.consec_rej >= 4:
                self.recent = []
                self.consec_rej = 0
                add_pair = False
                self.reseeds += 1
            else:
                self.artifact_count += 1
                self.prev_clean = False
                return False
        else:
            self.consec_rej = 0

        if add_pair:
            self.sum_sq_diff = f(self.sum_sq_diff + f(diff * diff))
            self.pair_count += 1
            if absf(diff) > f(50.0):
                self.nn50_count += 1

        self.clean.append(rr)
        self.last_rr = rr
        self.prev_clean = True

        self.recent.append(rr)
        if len(self.recent) > 5:
            self.recent = self.recent[1:]

        inst_hr = int(round(f(f(60000.0) / rr)))
        if self.min_hr == 0 or inst_hr < self.min_hr:
            self.min_hr = inst_hr
        if inst_hr > self.max_hr:
            self.max_hr = inst_hr
        return True

    def add_gap(self):
        self.prev_clean = False


# ------------------------------------------------------------------- NEW ----
WINDOW_SIZE = 11


def bubble_prefix(arr, n):
    """Literal port of sortFloatPrefix (used by tests to prove sorted() ok)."""
    for i in range(n - 1):
        for j in range(n - i - 1):
            if arr[j] > arr[j + 1]:
                arr[j], arr[j + 1] = arr[j + 1], arr[j]


class NewCalc(_Base):
    def __init__(self, threshold_pct):
        # `private const ...f` values, rounded per the active float mode
        self.MIN_RR_MS = f(300.0)
        self.MAX_RR_MS = f(2000.0)
        self.MAX_RSA_DEV = f(0.55)
        self.MAX_SLOPE_JUMP = f(0.32)
        self.TREND_DAMP = f(0.65)
        self.HIGH_RSA_MAD_FRAC = f(0.08)
        self.thr = f(f(float(threshold_pct)) / f(100.0))
        self.reset()

    def reset(self):
        self.clean = []
        self.recent = []
        self.win_med = f(0.0)
        self.win_mad = f(0.0)
        self.prev_clean = False
        self.prev2_clean = False
        self.last_rej_short = False
        self.consec_rej = 0
        self.sum_sq_diff = f(0.0)
        self.pair_count = 0
        self.nn50_count = 0
        self.total_beats = 0
        self.artifact_count = 0
        self.min_hr = 0
        self.max_hr = 0
        self.last_rr = f(0.0)
        self.reseeds = 0

    def add_beat(self, rr):
        rr = f(rr)
        self.total_beats += 1
        if rr < self.MIN_RR_MS or rr > self.MAX_RR_MS:
            self.artifact_count += 1
            self.prev_clean = False
            self.prev2_clean = False
            self.last_rej_short = rr < self.MIN_RR_MS
            return False

        win_size = len(self.recent)
        clean_count = len(self.clean)
        med = self.win_med if win_size >= 3 else f(0.0)
        prev = self.clean[clean_count - 1] if clean_count > 0 else f(0.0)

        rejected = self._is_beat_artifact(rr, med, prev, win_size, clean_count)

        add_pair = False
        diff = f(0.0)
        if (not rejected) and self.prev_clean and prev > f(0.0):
            diff = f(rr - prev)
            add_pair = True

        if rejected:
            self.last_rej_short = (
                med > f(0.0)
                and rr < f(med * f(f(1.0) - f(f(0.5) * self.thr))))
            self.consec_rej += 1
            if self.consec_rej >= 4:
                self.recent = []
                self.win_med = f(0.0)
                self.win_mad = f(0.0)
                self.consec_rej = 0
                self.last_rej_short = False
                self.prev2_clean = False
                add_pair = False
                self.reseeds += 1
            else:
                self.artifact_count += 1
                self.prev_clean = False
                self.prev2_clean = False
                return False
        else:
            self.consec_rej = 0
            self.last_rej_short = False

        if add_pair:
            self.sum_sq_diff = f(self.sum_sq_diff + f(diff * diff))
            self.pair_count += 1
            if absf(diff) > f(50.0):
                self.nn50_count += 1
            self.prev2_clean = True
        else:
            self.prev2_clean = False

        self.clean.append(rr)
        self.last_rr = rr
        self.prev_clean = True

        self._push_recent(rr)
        self._update_window_stats()

        inst_hr = int(round(f(f(60000.0) / rr)))
        if self.min_hr == 0 or inst_hr < self.min_hr:
            self.min_hr = inst_hr
        if inst_hr > self.max_hr:
            self.max_hr = inst_hr
        return True

    def add_gap(self):
        self.prev_clean = False
        self.prev2_clean = False
        self.last_rej_short = False

    def _is_beat_artifact(self, rr, med, prev, win_size, clean_count):
        thr = self.thr
        half_thr = f(f(0.5) * thr)
        # Compensatory pause guard
        if self.last_rej_short and med > f(0.0):
            if f(f(rr - med) / med) > half_thr:
                return True
            if (prev > f(0.0) and f(f(rr - prev) / prev) > half_thr
                    and rr > med):
                return True

        if self.prev_clean and prev > f(0.0):
            jump_frac = f(absf(f(rr - prev)) / prev)
        else:
            jump_frac = f(0.0)
        pred_err = f(999.0)
        if self.prev_clean and self.prev2_clean and clean_count >= 2:
            prev2 = self.clean[clean_count - 2]
            pred = f(prev + f(self.TREND_DAMP * f(prev - prev2)))
            pred_err = f(absf(f(rr - pred)) / prev)

        thr_p = f(thr + f(0.05))
        jump_cap = minf(thr_p, f(0.25))
        pred_cap = minf(thr_p, f(0.24))
        mad_frac = (f(self.win_mad / med)
                    if (win_size >= 5 and med > f(0.0)) else f(0.0))
        high_rsa_or_startup = (win_size < 8
                               or mad_frac >= self.HIGH_RSA_MAD_FRAC)
        smooth_step = self.prev_clean and (
            jump_frac <= jump_cap
            or (self.prev2_clean and high_rsa_or_startup
                and jump_frac <= self.MAX_SLOPE_JUMP
                and pred_err <= pred_cap))

        if med > f(0.0):
            dev_med = f(absf(f(rr - med)) / med)
            med_tol = thr
            if win_size >= 5:
                mad_scale = f(2.0) if self.prev_clean else f(1.0)
                med_tol = minf(f(thr + f(mad_scale * mad_frac)),
                               self.MAX_RSA_DEV)
            if dev_med > med_tol:
                smooth_override = (smooth_step and self.prev2_clean
                                   and high_rsa_or_startup
                                   and pred_err <= pred_cap
                                   and dev_med <= self.MAX_RSA_DEV)
                post_reject_anchor = (
                    (not self.prev_clean) and prev > f(0.0)
                    and f(absf(f(rr - prev)) / prev) <= thr
                    and dev_med <= self.MAX_RSA_DEV)
                if (not smooth_override) and (not post_reject_anchor):
                    return True

        if self.prev_clean and prev > f(0.0) and (not smooth_step):
            return True
        return False

    def _push_recent(self, rr):
        if len(self.recent) < WINDOW_SIZE:
            self.recent.append(rr)
            return
        for i in range(WINDOW_SIZE - 1):
            self.recent[i] = self.recent[i + 1]
        self.recent[WINDOW_SIZE - 1] = rr

    def _update_window_stats(self):
        n = len(self.recent)
        if n < 3:
            self.win_med = f(0.0)
            self.win_mad = f(0.0)
            return
        scratch = list(self.recent)
        scratch.sort()  # == sortFloatPrefix (test proves)
        self.win_med = self._median_sorted(scratch, n)
        if n < 5:
            self.win_mad = f(0.0)
            return
        scratch = [absf(f(scratch[i] - self.win_med)) for i in range(n)]
        scratch.sort()
        self.win_mad = self._median_sorted(scratch, n)

    @staticmethod
    def _median_sorted(arr, n):
        if n % 2 == 1:
            return arr[n // 2]
        return f(f(arr[n // 2 - 1] + arr[n // 2]) / f(2.0))
