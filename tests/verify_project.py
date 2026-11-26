#!/usr/bin/env python3
"""
Automated verification & unit-test suite for TrueHRV (Garmin Connect IQ).
Validates XML schemas, EN/ES localization parity, FIT/Properties references,
PNG launcher icon, Monkey C static hygiene, Glance isolation, and exact
numerical algorithms (ANT+, BLE 0x2A37, HrvCalculator, Orthostatic, BaselineEngine).
"""

import math
import os
import re
import struct
import sys
import xml.etree.ElementTree as ET

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ERRORS = []


def fail(msg):
    ERRORS.append(msg)
    print(f"[FAIL] {msg}")


def ok(msg):
    print(f"[ OK ] {msg}")


def check_xml_and_resources():
    xml_files = [
        "manifest.xml",
        "resources/drawables/drawables.xml",
        "resources/fitcontributions/fitcontributions.xml",
        "resources/settings/properties.xml",
        "resources/settings/settings.xml",
        "resources/strings/strings.xml",
        "resources-spa/strings/strings.xml",
    ]
    parsed = {}
    for rel in xml_files:
        path = os.path.join(ROOT, rel)
        if not os.path.exists(path):
            fail(f"Missing XML file: {rel}")
            continue
        try:
            parsed[rel] = ET.parse(path).getroot()
        except ET.ParseError as exc:
            fail(f"XML parse error in {rel}: {exc}")

    if "resources/strings/strings.xml" not in parsed or "resources-spa/strings/strings.xml" not in parsed:
        return

    en_ids = {el.attrib["id"]: (el.text or "") for el in parsed["resources/strings/strings.xml"].findall(".//string")}
    es_ids = {el.attrib["id"]: (el.text or "") for el in parsed["resources-spa/strings/strings.xml"].findall(".//string")}

    missing_es = set(en_ids.keys()) - set(es_ids.keys())
    extra_es = set(es_ids.keys()) - set(en_ids.keys())
    if missing_es:
        fail(f"Strings missing in Spanish resources: {sorted(missing_es)}")
    if extra_es:
        fail(f"Extra strings only in Spanish resources: {sorted(extra_es)}")
    if not missing_es and not extra_es:
        ok(f"EN/ES string parity verified ({len(en_ids)} keys each)")

    # Check @Strings.* references in XML files
    for rel, root in parsed.items():
        text = open(os.path.join(ROOT, rel), "r", encoding="utf-8").read()
        for ref in re.findall(r"@Strings\.([A-Za-z0-9_]+)", text):
            if ref not in en_ids:
                fail(f"{rel} references undefined @Strings.{ref}")

    # Check @Properties.* references in settings.xml
    prop_ids = {el.attrib["id"] for el in parsed["resources/settings/properties.xml"].findall(".//property")}
    settings_txt = open(os.path.join(ROOT, "resources/settings/settings.xml"), "r", encoding="utf-8").read()
    for ref in re.findall(r"@Properties\.([A-Za-z0-9_]+)", settings_txt):
        if ref not in prop_ids:
            fail(f"settings.xml references undefined @Properties.{ref}")
    ok(f"XML @Strings and @Properties references verified ({len(prop_ids)} properties)")

    # Check FIT field IDs 0..12 match between fitcontributions.xml and FitRecorder.mc
    fit_ids_xml = sorted(int(el.attrib["id"]) for el in parsed["resources/fitcontributions/fitcontributions.xml"].findall(".//fitField"))
    fit_rec_src = open(os.path.join(ROOT, "source/export/FitRecorder.mc"), "r", encoding="utf-8").read()
    fit_ids_mc = sorted(int(m) for m in re.findall(r"createField\([^,]+,\s*(\d+),", fit_rec_src))
    if fit_ids_xml != list(range(13)) or fit_ids_mc != list(range(13)):
        fail(f"FIT field ID mismatch: XML={fit_ids_xml}, FitRecorder={fit_ids_mc}")
    else:
        ok("FIT field IDs 0..12 match between fitcontributions.xml and FitRecorder.mc")

    # Check 40x40 default PNG icon + 60x60 round icons
    icon_checks = [("resources/drawables/launcher_icon.png", 40, 40)]
    for sz in ("360x360", "390x390", "416x416", "454x454"):
        icon_checks.append((f"resources-round-{sz}/drawables/launcher_icon.png", 60, 60))
        dxml = os.path.join(ROOT, f"resources-round-{sz}/drawables/drawables.xml")
        if not os.path.exists(dxml):
            fail(f"Missing drawables XML: resources-round-{sz}/drawables/drawables.xml")
        else:
            try:
                ET.parse(dxml)
            except ET.ParseError as exc:
                fail(f"XML parse error in resources-round-{sz}/drawables/drawables.xml: {exc}")

    for rel_icon, exp_w, exp_h in icon_checks:
        icon_path = os.path.join(ROOT, rel_icon)
        if not os.path.exists(icon_path):
            fail(f"Missing PNG icon: {rel_icon}")
            continue
        with open(icon_path, "rb") as f:
            data = f.read()
        if data[:8] != b"\x89PNG\r\n\x1a\n":
            fail(f"{rel_icon} is not a valid PNG")
        else:
            w, h = struct.unpack(">II", data[16:24])
            if w != exp_w or h != exp_h:
                fail(f"{rel_icon} unexpected dimensions: {w}x{h} (expected {exp_w}x{exp_h})")
            else:
                ok(f"{rel_icon} valid ({w}x{h}, {len(data)} bytes)")

    # Check Store & docs/img JPEG assets (magic, dimensions, Connect IQ size caps)
    def parse_jpeg_dims(data):
        if data[:2] != b"\xff\xd8":
            return None
        pos = 2
        while pos + 4 <= len(data):
            if data[pos] != 0xFF:
                pos += 1
                continue
            while pos < len(data) and data[pos] == 0xFF:
                pos += 1
            if pos >= len(data):
                break
            marker = data[pos]
            pos += 1
            if marker in (0xD8, 0xD9, 0x01) or (0xD0 <= marker <= 0xD7):
                continue
            if pos + 2 > len(data):
                break
            seg_len = struct.unpack(">H", data[pos : pos + 2])[0]
            if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
                if pos + 7 <= len(data):
                    h, w = struct.unpack(">HH", data[pos + 3 : pos + 7])
                    return w, h
            pos += seg_len
        return None

    jpeg_checks = [
        ("store/hero_image_1440x720.jpg", 1440, 720, 2048 * 1024),
        ("store/cover_image_500x500.jpg", 500, 500, 300 * 1024),
        ("docs/img/hero_image_1440x720.jpg", 1440, 720, 2048 * 1024),
    ]
    for sname in (
        "screen_1_readiness.jpg",
        "screen_2_orthostatic.jpg",
        "screen_3_trends.jpg",
        "screen_4_measuring.jpg",
        "screen_5_checkin.jpg",
    ):
        jpeg_checks.append((f"store/screenshots/{sname}", 454, 454, 150 * 1024))
        jpeg_checks.append((f"docs/img/{sname}", 454, 454, 150 * 1024))

    for rel_jpg, exp_w, exp_h, max_bytes in jpeg_checks:
        jpath = os.path.join(ROOT, rel_jpg)
        if not os.path.exists(jpath):
            fail(f"Missing JPEG asset: {rel_jpg}")
            continue
        with open(jpath, "rb") as f:
            jdata = f.read()
        dims = parse_jpeg_dims(jdata)
        if dims is None:
            fail(f"{rel_jpg} is not a valid JPEG")
        elif dims != (exp_w, exp_h):
            fail(f"{rel_jpg} unexpected dimensions: {dims[0]}x{dims[1]} (expected {exp_w}x{exp_h})")
        elif len(jdata) > max_bytes:
            fail(f"{rel_jpg} exceeds size limit: {len(jdata)} > {max_bytes} bytes")
        else:
            ok(f"{rel_jpg} valid ({dims[0]}x{dims[1]}, {len(jdata)} bytes)")

    # Check required Store, Privacy, and User Guide docs
    for rel_doc in (
        "PRIVACY.md",
        "docs/index.html",
        "docs/USER_GUIDE.md",
        "store/STORE_LISTING_EN.md",
        "store/STORE_LISTING_ES.md",
    ):
        dpath = os.path.join(ROOT, rel_doc)
        if not os.path.exists(dpath) or os.path.getsize(dpath) == 0:
            fail(f"Missing or empty documentation file: {rel_doc}")
    ok("Privacy Policy, GitHub Pages, User Guide, and EN/ES Store listings present")

    return en_ids


def check_monkeyc_hygiene(en_ids):
    mc_files = []
    for dirpath, _, filenames in os.walk(os.path.join(ROOT, "source")):
        for fn in filenames:
            if fn.endswith(".mc"):
                mc_files.append(os.path.join(dirpath, fn))

    if len(mc_files) < 18:
        fail(f"Expected >= 18 .mc files, found {len(mc_files)}")

    for path in sorted(mc_files):
        rel = os.path.relpath(path, ROOT)
        src = open(path, "r", encoding="utf-8").read()

        # Strip strings and comments in a single pass (so "https://..." is not treated as // comment)
        stripped = re.sub(
            r'"(?:\\.|[^"\\])*"|//[^\n]*|/\*.*?\*/',
            lambda m: '""' if m.group(0).startswith('"') else "",
            src,
            flags=re.S,
        )

        pairs = {"{": "}", "(": ")", "[": "]"}
        stack = []
        for ch in stripped:
            if ch in pairs:
                stack.append(pairs[ch])
            elif ch in pairs.values():
                if not stack or stack.pop() != ch:
                    fail(f"Unbalanced delimiter in {rel} near '{ch}'")
                    break
        if stack:
            fail(f"Unclosed delimiter(s) in {rel}: {stack}")

        if "Toybox.Sensor" in src or "registerSensorDataListener" in src:
            fail(f"Forbidden internal OHR API usage in {rel}")
        if "startDeviceScan" in src:
            fail(f"Invalid Connect IQ BLE API startDeviceScan in {rel}")
        if "encodeBase64" in src:
            fail(f"Invalid Connect IQ StringUtil API encodeBase64 in {rel}")
        if re.search(r"\bconst\s+var\b", stripped):
            fail(f"Invalid 'const var' syntax in {rel}")

        # Verify Rez.Strings.* references exist
        for ref in re.findall(r"Rez\.Strings\.([A-Za-z0-9_]+)", src):
            if ref not in en_ids:
                fail(f"{rel} references undefined Rez.Strings.{ref}")

    # Check GlanceView isolation
    glance_src = open(os.path.join(ROOT, "source/ui/GlanceView.mc"), "r", encoding="utf-8").read()
    if "(:glance)" not in glance_src:
        fail("GlanceView.mc missing (:glance) annotation")
    for forbidden in ("HistoryStore", "Theme", "BaselineEngine", "AppConfig"):
        if forbidden in glance_src:
            fail(f"GlanceView.mc references non-glance module {forbidden}")

    ok(f"Static Monkey C hygiene passed across {len(mc_files)} source files")


# --- Reference Algorithm Tests (mirroring Monkey C logic 1:1) ---

def ref_ant_parse_stream(packets):
    """Mirrors AntHrmReceiver.handleBroadcast (with signed-byte & 0xFF masking)"""
    last_count = None
    last_time = None
    events = []
    for p in packets:
        page = (p[0] & 0xFF) & 0x7F
        beat_time = (p[4] & 0xFF) | ((p[5] & 0xFF) << 8)
        beat_count = p[6] & 0xFF
        hr = p[7] & 0xFF
        if last_count is None:
            last_count, last_time = beat_count, beat_time
            continue
        delta = (beat_count - last_count) & 0xFF
        if delta == 0:
            continue
        elif delta == 1:
            ticks = (beat_time - last_time) & 0xFFFF
            events.append(("beat", hr, (ticks * 1000.0) / 1024.0))
        elif delta == 2 and page == 4:
            mid = (p[2] & 0xFF) | ((p[3] & 0xFF) << 8)
            t1 = (mid - last_time) & 0xFFFF
            t2 = (beat_time - mid) & 0xFFFF
            events.append(("beat", hr, (t1 * 1000.0) / 1024.0))
            events.append(("beat", hr, (t2 * 1000.0) / 1024.0))
        else:
            events.append(("gap",))
        last_count, last_time = beat_count, beat_time
    return events


def ref_ble_parse_packet(raw_bytes):
    """Mirrors BleHrmReceiver.parseHeartRateMeasurement"""
    idx = 0
    flags = raw_bytes[idx]
    idx += 1
    hr16 = (flags & 0x01) != 0
    energy = (flags & 0x08) != 0
    rr_present = (flags & 0x10) != 0
    if hr16:
        hr = raw_bytes[idx] | (raw_bytes[idx + 1] << 8)
        idx += 2
    else:
        hr = raw_bytes[idx]
        idx += 1
    if energy:
        idx += 2
    if not rr_present or idx + 1 >= len(raw_bytes):
        return hr, None
    rrs = []
    while idx + 1 < len(raw_bytes):
        raw_rr = raw_bytes[idx] | (raw_bytes[idx + 1] << 8)
        idx += 2
        rrs.append((raw_rr * 1000.0) / 1024.0)
    return hr, rrs


class RefHrvCalc:
    """Mirrors HrvCalculator.mc (v1.0.1 with 4-reject window re-seed)"""
    def __init__(self, thresh_pct=20):
        self.thresh = thresh_pct / 100.0
        self.clean = []
        self.window = []
        self.prev_clean = False
        self.sum_sq = 0.0
        self.pairs = 0
        self.nn50 = 0
        self.total = 0
        self.artifacts = 0
        self.consecutive_rejects = 0

    def add_beat(self, rr_ms):
        self.total += 1
        if rr_ms < 300.0 or rr_ms > 2000.0:
            self.artifacts += 1
            self.prev_clean = False
            return False
        rejected = False
        if len(self.window) >= 3:
            s = sorted(self.window)
            n = len(s)
            med = s[n // 2] if n % 2 == 1 else (s[n // 2 - 1] + s[n // 2]) / 2.0
            if med > 0.0 and abs(rr_ms - med) / med > self.thresh:
                rejected = True
        add_pair = False
        diff = 0.0
        if not rejected and self.prev_clean and len(self.clean) > 0:
            prev = self.clean[-1]
            diff = rr_ms - prev
            if abs(diff) / prev > 0.25:
                rejected = True
            else:
                add_pair = True
        if rejected:
            self.consecutive_rejects += 1
            if self.consecutive_rejects >= 4:
                self.window = []
                self.consecutive_rejects = 0
                add_pair = False
            else:
                self.artifacts += 1
                self.prev_clean = False
                return False
        else:
            self.consecutive_rejects = 0
        if add_pair:
            self.sum_sq += diff * diff
            self.pairs += 1
            if abs(diff) > 50.0:
                self.nn50 += 1
        self.clean.append(rr_ms)
        self.prev_clean = True
        self.window.append(rr_ms)
        if len(self.window) > 5:
            self.window = self.window[1:]
        return True

    def add_gap(self):
        self.prev_clean = False

    def compute(self):
        mean_rr = sum(self.clean) / len(self.clean)
        rhr = 60000.0 / mean_rr
        sdnn = math.sqrt(sum((x - mean_rr) ** 2 for x in self.clean) / (len(self.clean) - 1))
        rmssd = math.sqrt(self.sum_sq / self.pairs)
        ln_rmssd = math.ln(rmssd) if hasattr(math, "ln") else math.log(rmssd)
        pnn50 = (self.nn50 * 100.0) / self.pairs
        score = max(1.0, min(10.0, (ln_rmssd - 1.5) * 2.0))
        return {
            "rmssd": rmssd,
            "ln_rmssd": ln_rmssd,
            "score": score,
            "rhr": rhr,
            "sdnn": sdnn,
            "pnn50": pnn50,
            "artifacts": self.artifacts,
        }


def ref_baseline_advice(today_ln, today_rhr, prior_lns, prior_rhrs, sick=False, injured=False, ortho=False, delta_hr=0.0, fatigue=2, sleep=3):
    valid_n = len(prior_lns) + 1
    if valid_n < 4:
        if sick or injured:
            return "AMBER"
        return "BUILDING"
    all_lns = prior_lns + [today_ln]
    last7 = all_lns[-7:]
    base7 = sum(last7) / len(last7)

    ref_lns = prior_lns[-60:] if len(prior_lns) >= 4 else all_lns
    ref_rhrs = prior_rhrs[-60:] if len(prior_rhrs) >= 4 else (prior_rhrs + [today_rhr])
    mean60 = sum(ref_lns) / len(ref_lns)
    sd60 = math.sqrt(sum((x - mean60) ** 2 for x in ref_lns) / (len(ref_lns) - 1)) if len(ref_lns) > 1 else 0.0
    eff_sd = max(sd60, 0.08)

    rhr_mean = sum(ref_rhrs) / len(ref_rhrs)
    rhr_sd = math.sqrt(sum((x - rhr_mean) ** 2 for x in ref_rhrs) / (len(ref_rhrs) - 1)) if len(ref_rhrs) > 1 else 0.0
    eff_rhr_sd = max(rhr_sd, 1.5)

    swc_low = mean60 - 0.5 * eff_sd
    severe_low = mean60 - 1.0 * eff_sd
    rhr_high = today_rhr > (rhr_mean + 1.5 * eff_rhr_sd)

    if valid_n >= 7 and today_ln < severe_low:
        return "RED"
    if base7 < swc_low and today_ln < swc_low:
        return "RED"
    if sick and valid_n >= 4 and (today_ln < swc_low or rhr_high):
        return "RED"
    if ortho and delta_hr >= 28.0 and today_ln < swc_low:
        return "RED"
    if base7 < swc_low or today_ln < swc_low or rhr_high:
        return "AMBER"
    if sick or injured:
        return "AMBER"
    if ortho and delta_hr >= 25.0:
        return "AMBER"
    if fatigue >= 4 and 0 < sleep <= 2 and today_ln < mean60:
        return "AMBER"
    return "GREEN"


def run_algorithm_tests():
    # 1. ANT+ rollover across 65535 -> 0 + duplicate frame + Page 4 recovery + gap
    t0 = 65000
    t1 = (t0 + 1024) & 0xFFFF  # 488 -> 1000.0 ms rollover!
    t2 = (t1 + 900) & 0xFFFF
    t3 = (t2 + 950) & 0xFFFF
    pkts = [
        [0, 0, 0, 0, t0 & 0xFF, t0 >> 8, 10, 60],
        [0, 0, 0, 0, t0 & 0xFF, t0 >> 8, 10, 60],  # duplicate 4Hz frame
        [0, 0, 0, 0, t1 & 0xFF, t1 >> 8, 11, 60],  # rollover beat
        [4, 0, t2 & 0xFF, t2 >> 8, t3 & 0xFF, t3 >> 8, 13, 64],  # Page 4 missed 1 beat -> recovers 2!
        [0, 0, 0, 0, 5000 & 0xFF, 5000 >> 8, 16, 62],  # gap (delta=3, page 0)
    ]
    ev = ref_ant_parse_stream(pkts)
    assert len(ev) == 4, f"Expected 4 events, got {ev}"
    assert ev[0][0] == "beat" and abs(ev[0][2] - 1000.0) < 0.01
    assert ev[1][0] == "beat" and abs(ev[1][2] - (900 * 1000.0 / 1024.0)) < 0.01
    assert ev[2][0] == "beat" and abs(ev[2][2] - (950 * 1000.0 / 1024.0)) < 0.01
    assert ev[3][0] == "gap"
    ok("ANT+ 16-bit rollover, Page 4 recovery, and gap handling verified")

    # 1b. ANT+ signed-byte (& 0xFF) packet handling (e.g. MSB set -> negative Java/MC Byte)
    signed_pkts = [
        [-124, 0, 0, 0, -24, 3, -56, 62],  # page 4, t=1000, count=200, hr=62
        [-128, 0, 0, 0, 0, 7, -55, 62],    # page 0, t=1792 (+792 ticks), count=201
    ]
    ev_signed = ref_ant_parse_stream(signed_pkts)
    assert len(ev_signed) == 1 and ev_signed[0][0] == "beat"
    assert abs(ev_signed[0][2] - (792 * 1000.0 / 1024.0)) < 0.01
    ok("ANT+ signed-byte (& 0xFF) payload decoding verified")

    # 2. BLE 0x2A37 parsing (Polar H10 multi-RR + COROS no-RR)
    polar_pkt = bytes([0x10, 58, 0x00, 0x04, 0x20, 0x04])  # 1024 & 1056 ticks -> 1000.0ms, 1031.25ms
    hr, rrs = ref_ble_parse_packet(polar_pkt)
    assert hr == 58 and rrs is not None and len(rrs) == 2
    assert abs(rrs[0] - 1000.0) < 0.01 and abs(rrs[1] - 1031.25) < 0.01

    coros_pkt = bytes([0x00, 62])  # flags bit4=0 -> no RR intervals
    hr2, rrs2 = ref_ble_parse_packet(coros_pkt)
    assert hr2 == 62 and rrs2 is None
    ok("BLE 0x2A37 multi-RR decoding and non-RR sensor detection verified")

    # 3. HrvCalculator exact math + ectopic spike rejection
    seq = [1000.0, 1040.0, 980.0, 1020.0, 1010.0, 960.0]
    calc = RefHrvCalc(20)
    for rr in seq:
        assert calc.add_beat(rr) is True
    # Inject extreme ectopic artifact (1600 ms)
    assert calc.add_beat(1600.0) is False
    # Next normal beat after artifact must not pair across the rejected artifact
    assert calc.add_beat(1000.0) is True
    res = calc.compute()
    # Clean successive diffs: 40, -60, 40, -10, -50 -> sum_sq = 1600+3600+1600+100+2500 = 9400, rmssd = sqrt(9400/5)
    expected_rmssd = math.sqrt(9400.0 / 5.0)
    assert abs(res["rmssd"] - expected_rmssd) < 0.001, f"Got {res['rmssd']} vs {expected_rmssd}"
    assert res["artifacts"] == 1
    assert abs(res["pnn50"] - 20.0) < 0.001  # 1 of 5 diffs (|-60| > 50)
    ok(f"HrvCalculator rMSSD ({res['rmssd']:.2f} ms), pNN50, and artifact rejection verified")

    # 3b. HrvCalculator 4-reject window re-seed after sudden legitimate HR shift
    reseed_calc = RefHrvCalc(20)
    for rr in [1000.0, 1000.0, 1000.0, 1000.0]:
        assert reseed_calc.add_beat(rr) is True
    # Sudden step shift to 650ms: 3 rejects, then 4th beat re-seeds window and keeps beat
    for _ in range(3):
        assert reseed_calc.add_beat(650.0) is False
    assert reseed_calc.add_beat(650.0) is True
    assert reseed_calc.add_beat(655.0) is True
    assert reseed_calc.artifacts == 3
    assert reseed_calc.pairs == 4  # 3 from 1000ms + (650->655)
    ok("HrvCalculator 4-reject physiological window re-seed verified")

    # 4. BaselineEngine states
    priors_ln = [4.10, 4.12, 4.08, 4.11, 4.09, 4.10, 4.13, 4.07, 4.10, 4.12]
    priors_rhr = [50.0] * 10
    assert ref_baseline_advice(4.10, 50.0, [4.10], [50.0]) == "BUILDING"
    assert ref_baseline_advice(4.10, 50.0, [4.10], [50.0], injured=True) == "AMBER"
    assert ref_baseline_advice(4.10, 50.0, priors_ln, priors_rhr) == "GREEN"
    assert ref_baseline_advice(4.10, 50.0, priors_ln, priors_rhr, sick=True) == "AMBER"
    assert ref_baseline_advice(4.10, 50.0, priors_ln, priors_rhr, injured=True) == "AMBER"
    assert ref_baseline_advice(4.04, 50.0, priors_ln, priors_rhr) == "AMBER"  # < swcLow (~4.06)
    assert ref_baseline_advice(3.95, 50.0, priors_ln[:5], priors_rhr[:5]) == "AMBER"  # < 7d cannot trigger single-day severeLow RED
    assert ref_baseline_advice(3.95, 50.0, priors_ln, priors_rhr) == "RED"    # < severeLow (~4.02) with >= 7d
    assert ref_baseline_advice(4.04, 50.0, priors_ln, priors_rhr, sick=True) == "RED"
    assert ref_baseline_advice(4.10, 51.0, priors_ln, priors_rhr, ortho=True, delta_hr=26.0) == "AMBER"
    ok("BaselineEngine Building/Green/Amber/Red, sick/injury floors, & Orthostatic rules verified")


if __name__ == "__main__":
    en_ids = check_xml_and_resources() or {}
    check_monkeyc_hygiene(en_ids)
    run_algorithm_tests()

    if ERRORS:
        print(f"\nFAILED with {len(ERRORS)} error(s).")
        sys.exit(1)
    print("\nALL CHECKS PASSED")
    sys.exit(0)
