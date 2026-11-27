"""Exploratory tightened parameter variants of NewCalc evaluated prior to selecting MAD_WIDEN_MIN_FRAC = 0.05."""
from mc_port import NewCalc, f, absf, minf

class Variant(NewCalc):
    widen_gate = 0.0      # MAD widening of median tolerance only if madFrac >= gate
    startup_cap = None    # extra dev-from-median allowed for smooth override while winSize<8
    anchor_cap = None     # extra dev-from-median allowed for postRejectAnchor

    def _is_beat_artifact(self, rr, med, prev, win_size, clean_count):
        thr = self.thr
        half_thr = f(f(0.5) * thr)
        if self.last_rej_short and med > f(0.0):
            if f(f(rr - med) / med) > half_thr:
                return True
            if (prev > f(0.0) and f(f(rr - prev) / prev) > half_thr and rr > med):
                return True
        jump_frac = f(absf(f(rr - prev)) / prev) if (self.prev_clean and prev > f(0.0)) else f(0.0)
        pred_err = f(999.0)
        if self.prev_clean and self.prev2_clean and clean_count >= 2:
            prev2 = self.clean[clean_count - 2]
            pred = f(prev + f(self.TREND_DAMP * f(prev - prev2)))
            pred_err = f(absf(f(rr - pred)) / prev)
        thr_p = f(thr + f(0.05))
        jump_cap = minf(thr_p, f(0.25)); pred_cap = minf(thr_p, f(0.24))
        mad_frac = f(self.win_mad / med) if (win_size >= 5 and med > f(0.0)) else f(0.0)
        high = (win_size < 8 or mad_frac >= self.HIGH_RSA_MAD_FRAC)
        smooth_step = self.prev_clean and (jump_frac <= jump_cap or (
            self.prev2_clean and high and jump_frac <= self.MAX_SLOPE_JUMP and pred_err <= pred_cap))
        if med > f(0.0):
            dev_med = f(absf(f(rr - med)) / med)
            med_tol = thr
            if win_size >= 5:
                mad_scale = f(2.0) if self.prev_clean else f(1.0)
                widen = f(mad_scale * mad_frac) if mad_frac >= self.widen_gate else f(0.0)
                med_tol = minf(f(thr + widen), self.MAX_RSA_DEV)
            if dev_med > med_tol:
                cap_s = self.MAX_RSA_DEV
                if win_size < 8 and self.startup_cap is not None:
                    cap_s = minf(cap_s, f(thr + f(self.startup_cap)))
                cap_a = self.MAX_RSA_DEV
                if self.anchor_cap is not None:
                    cap_a = minf(cap_a, f(thr + f(self.anchor_cap)))
                smooth_override = (smooth_step and self.prev2_clean and high
                                   and pred_err <= pred_cap and dev_med <= cap_s)
                post_anchor = ((not self.prev_clean) and prev > f(0.0)
                               and f(absf(f(rr - prev)) / prev) <= thr and dev_med <= cap_a)
                if (not smooth_override) and (not post_anchor):
                    return True
        if self.prev_clean and prev > f(0.0) and (not smooth_step):
            return True
        return False

def make(name):
    attrs = {"vA": dict(widen_gate=0.08),
             "vB": dict(startup_cap=0.05, anchor_cap=0.05),
             "vC": dict(widen_gate=0.08, startup_cap=0.05, anchor_cap=0.05),
             "vD": dict(widen_gate=0.05, startup_cap=0.05, anchor_cap=0.05),
             "vE": dict(widen_gate=0.03),
             "vF": dict(widen_gate=0.05),
             "vG": dict(widen_gate=0.065)}[name]
    return type(name, (Variant,), attrs)
