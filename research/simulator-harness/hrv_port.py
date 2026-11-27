#!/usr/bin/env python3
"""Independent Python ports of HrvCalculator.mc (NEW and LEGACY filter).

Written directly from the Monkey C sources, stdlib only.  Every Float
operation goes through R(): either IEEE binary32 rounding (faithful to
Monkey C Float) or identity (plain float64) selected per instance.
"""
import math
import struct


def f32(x):
    return struct.unpack("<f", struct.pack("<f", x))[0]


def ident(x):
    return x


def mround(x):
    """Math.round(): nearest, ties away from zero (values are > 0)."""
    return math.floor(x + 0.5)


class _Common:
    """computeResult / getters shared by both versions (unchanged)."""

    def _result(self, R):
        n = len(self.clean)
        res = dict(total=self.total, valid=n, art=self.art,
                   minHr=self.min_hr, maxHr=self.max_hr,
                   rmssd=0.0, ln=0.0, score=1.0, rhr=0.0, sdnn=0.0,
                   pnn50=0.0, meanRr=0.0)
        res["artPct"] = self.art_pct()
        if n > 0:
            s = 0.0
            for v in self.clean:
                s = R(s + v)
            mean = R(s / R(float(n)))
            res["meanRr"] = mean
            if mean > 0.0:
                res["rhr"] = R(60000.0 / mean)
            if n > 1:
                sm = 0.0
                for v in self.clean:
                    d = R(v - mean)
                    sm = R(sm + R(d * d))
                res["sdnn"] = R(math.sqrt(R(sm / R(float(n - 1)))))
        if self.pairs > 0:
            rm = R(math.sqrt(R(self.sumsq / R(float(self.pairs)))))
            res["rmssd"] = rm
            res["pnn50"] = R(R(R(float(self.nn50)) * 100.0)
                             / R(float(self.pairs)))
            if rm > 0.1:
                ln = R(math.log(rm))
                res["ln"] = ln
                raw = R(R(ln - 1.5) * 2.0)
                if raw < 1.0:
                    raw = 1.0
                elif raw > 10.0:
                    raw = 10.0
                res["score"] = raw
        ap = res["artPct"]
        if n < 20 or ap > 10.0:
            res["quality"] = 2
        elif ap >= 5.0:
            res["quality"] = 1
        else:
            res["quality"] = 0
        res["live"] = self.live_rmssd()
        res["lastRr"] = self.last_rr
        return res

    def art_pct(self):
        R = self.R
        if self.total == 0:
            return 0.0
        return R(R(R(float(self.art)) * 100.0) / R(float(self.total)))

    def live_rmssd(self):
        R = self.R
        if self.pairs < 5:
            return 0.0
        return R(math.sqrt(R(self.sumsq / R(float(self.pairs)))))

    def _hr(self, rr):
        R = self.R
        inst = int(mround(R(60000.0 / rr)))
        if self.min_hr == 0 or inst < self.min_hr:
            self.min_hr = inst
        if inst > self.max_hr:
            self.max_hr = inst


class NewPort(_Common):
    WINDOW_SIZE = 11

    gate = True   # MAD_WIDEN_MIN_FRAC gate of the patched .mc

    def __init__(self, thr_pct, f32mode=True):
        self.R = R = f32 if f32mode else ident
        self.trace = []   # (madFrac, winSize) per _is_artifact call
        self.MAD_WIDEN_MIN_FRAC = R(0.05)
        self.MIN_RR = 300.0
        self.MAX_RR = 2000.0
        self.MAX_RSA_DEV = R(0.55)
        self.MAX_SLOPE_JUMP = R(0.32)
        self.TREND_DAMP = R(0.65)
        self.HIGH_RSA_MAD_FRAC = R(0.08)
        self.thr = R(R(float(thr_pct)) / 100.0)
        self.clean = []
        self.window = []
        self.win_med = 0.0
        self.win_mad = 0.0
        self.prev_clean = False
        self.prev2_clean = False
        self.last_rej_short = False
        self.consec = 0
        self.sumsq = 0.0
        self.pairs = 0
        self.nn50 = 0
        self.total = 0
        self.art = 0
        self.min_hr = 0
        self.max_hr = 0
        self.last_rr = 0.0

    def add_gap(self):
        self.prev_clean = False
        self.prev2_clean = False
        self.last_rej_short = False

    def add_beat(self, rr):
        R = self.R
        rr = R(rr)
        self.total += 1
        if rr < self.MIN_RR or rr > self.MAX_RR:
            self.art += 1
            self.prev_clean = False
            self.prev2_clean = False
            self.last_rej_short = rr < self.MIN_RR
            return False

        win_size = len(self.window)
        clean_count = len(self.clean)
        med = self.win_med if win_size >= 3 else 0.0
        prev = self.clean[-1] if clean_count > 0 else 0.0

        rejected = self._is_artifact(rr, med, prev, win_size, clean_count)

        add_pair = False
        diff = 0.0
        if (not rejected) and self.prev_clean and prev > 0.0:
            diff = R(rr - prev)
            add_pair = True

        if rejected:
            self.last_rej_short = (
                med > 0.0
                and rr < R(med * R(1.0 - R(0.5 * self.thr))))
            self.consec += 1
            if self.consec >= 4:
                self.window = []
                self.win_med = 0.0
                self.win_mad = 0.0
                self.consec = 0
                self.last_rej_short = False
                self.prev2_clean = False
                add_pair = False
            else:
                self.art += 1
                self.prev_clean = False
                self.prev2_clean = False
                return False
        else:
            self.consec = 0
            self.last_rej_short = False

        if add_pair:
            self.sumsq = R(self.sumsq + R(diff * diff))
            self.pairs += 1
            if abs(diff) > 50.0:
                self.nn50 += 1
            self.prev2_clean = True
        else:
            self.prev2_clean = False

        self.clean.append(rr)
        self.last_rr = rr
        self.prev_clean = True

        self._push_window(rr)
        self._update_window_stats()
        self._hr(rr)
        return True

    def _is_artifact(self, rr, med, prev, win_size, clean_count):
        R = self.R
        thr = self.thr
        half = R(0.5 * thr)
        if self.last_rej_short and med > 0.0:
            if R(R(rr - med) / med) > half:
                return True
            if (prev > 0.0 and R(R(rr - prev) / prev) > half
                    and rr > med):
                return True

        jump = (R(abs(R(rr - prev)) / prev)
                if (self.prev_clean and prev > 0.0) else 0.0)
        pred_err = 999.0
        if self.prev_clean and self.prev2_clean and clean_count >= 2:
            prev2 = self.clean[clean_count - 2]
            pred = R(prev + R(self.TREND_DAMP * R(prev - prev2)))
            pred_err = R(abs(R(rr - pred)) / prev)

        base = R(thr + R(0.05))
        jump_cap = min(base, R(0.25))
        pred_cap = min(base, R(0.24))
        mad_frac = (R(self.win_mad / med)
                    if (win_size >= 5 and med > 0.0) else 0.0)
        self.trace.append((mad_frac, win_size))
        high = (win_size < 8) or (mad_frac >= self.HIGH_RSA_MAD_FRAC)
        smooth = self.prev_clean and (
            jump <= jump_cap
            or (self.prev2_clean and high
                and jump <= self.MAX_SLOPE_JUMP and pred_err <= pred_cap))

        if med > 0.0:
            dev = R(abs(R(rr - med)) / med)
            tol = thr
            if win_size >= 5 and (not self.gate
                                  or mad_frac >= self.MAD_WIDEN_MIN_FRAC):
                scale = 2.0 if self.prev_clean else 1.0
                tol = min(R(thr + R(scale * mad_frac)), self.MAX_RSA_DEV)
            if dev > tol:
                override = (smooth and self.prev2_clean and high
                            and pred_err <= pred_cap
                            and dev <= self.MAX_RSA_DEV)
                anchor = ((not self.prev_clean) and prev > 0.0
                          and R(abs(R(rr - prev)) / prev) <= thr
                          and dev <= self.MAX_RSA_DEV)
                if (not override) and (not anchor):
                    return True

        if self.prev_clean and prev > 0.0 and not smooth:
            return True
        return False

    def _push_window(self, rr):
        if len(self.window) < self.WINDOW_SIZE:
            self.window.append(rr)
            return
        self.window = self.window[1:] + [rr]

    def _median(self, s, n):
        R = self.R
        if n % 2 == 1:
            return s[n // 2]
        return R(R(s[n // 2 - 1] + s[n // 2]) / 2.0)

    def _update_window_stats(self):
        R = self.R
        n = len(self.window)
        if n < 3:
            self.win_med = 0.0
            self.win_mad = 0.0
            return
        s = sorted(self.window)
        self.win_med = self._median(s, n)
        if n < 5:
            self.win_mad = 0.0
            return
        dev = sorted(R(abs(R(v - self.win_med))) for v in s)
        self.win_mad = self._median(dev, n)

    def result(self):
        return self._result(self.R)


class PrevPort(NewPort):
    """NEW filter BEFORE the MAD_WIDEN_MIN_FRAC gate (previous .mc)."""
    gate = False


class LegacyPort(_Common):
    def __init__(self, thr_pct, f32mode=True):
        self.R = R = f32 if f32mode else ident
        self.thr = R(R(float(thr_pct)) / 100.0)
        self.clean = []
        self.window = []
        self.prev_clean = False
        self.consec = 0
        self.sumsq = 0.0
        self.pairs = 0
        self.nn50 = 0
        self.total = 0
        self.art = 0
        self.min_hr = 0
        self.max_hr = 0
        self.last_rr = 0.0

    def add_gap(self):
        self.prev_clean = False

    def add_beat(self, rr):
        R = self.R
        rr = R(rr)
        self.total += 1
        if rr < 300.0 or rr > 2000.0:
            self.art += 1
            self.prev_clean = False
            return False
        rejected = False
        if len(self.window) >= 3:
            s = sorted(self.window)
            n = len(s)
            med = (s[n // 2] if n % 2 == 1
                   else R(R(s[n // 2 - 1] + s[n // 2]) / 2.0))
            if med > 0.0:
                dev = R(abs(R(rr - med)) / med)
                if dev > self.thr:
                    rejected = True
        add_pair = False
        diff = 0.0
        if (not rejected) and self.prev_clean and len(self.clean) > 0:
            prev = self.clean[-1]
            diff = R(rr - prev)
            if R(abs(diff) / prev) > R(0.25):
                rejected = True
            else:
                add_pair = True
        if rejected:
            self.consec += 1
            if self.consec >= 4:
                self.window = []
                self.consec = 0
                add_pair = False
            else:
                self.art += 1
                self.prev_clean = False
                return False
        else:
            self.consec = 0
        if add_pair:
            self.sumsq = R(self.sumsq + R(diff * diff))
            self.pairs += 1
            if abs(diff) > 50.0:
                self.nn50 += 1
        self.clean.append(rr)
        self.last_rr = rr
        self.prev_clean = True
        self.window.append(rr)
        if len(self.window) > 5:
            self.window = self.window[1:]
        self._hr(rr)
        return True

    def result(self):
        return self._result(self.R)


def run(cls, seq, thr, f32mode=True):
    """Feed a sequence (value < 0 -> addGap). Returns (result, bits)."""
    c = cls(thr, f32mode)
    bits = []
    for v in seq:
        if v < 0.0:
            c.add_gap()
            bits.append("G")
        else:
            bits.append("1" if c.add_beat(v) else "0")
    return c.result(), "".join(bits)
