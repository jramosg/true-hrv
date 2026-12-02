import Toybox.Application.Properties;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;

// Runs on the Connect IQ virtual machine, not on a watch:
//   monkeyc -t -d fenix7pro -f monkey.jungle -o test.prg -y developer_key.der
//   monkeydo test.prg fenix7pro -t        (with the simulator running)
// `(:test)` code is left out of every normal build. The expected strings are
// computed with backend/src/truehrv_engine/rr_codec.py, so the watch encoder
// and the server decoder are held to the same bytes.
//
// Compiled for devices that carry the cloud code only (not fr245, fenix6,
// fenix6s, enduro, which build with the empty facade).

(:test, :cloudtest)
function cloudEncodesBeatsTheWayTheServerDecodesThem(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");
    Cloud.go(Cloud.OP_BEGIN, null, null);
    Cloud.go(Cloud.OP_BEAT, 1000.0f, true);   // 1024 ticks, kept
    Cloud.go(Cloud.OP_BEAT, 937.5f, true);    // 960 ticks, kept
    Cloud.go(Cloud.OP_BEAT, 1000.0f, false);  // 1024 ticks, rejected
    Cloud.go(Cloud.OP_GAP, null, null);       // sensor dropout
    Cloud.go(Cloud.OP_BEAT, 40000.0f, false); // saturates at 32767 ticks
    Cloud.go(Cloud.OP_BEAT, 800.0f, true);    // 819 ticks
    Cloud.go(Cloud.OP_FINISH, null, null);

    var rr = Cloud._rr;
    logger.debug("rr = " + rr);
    // 0400 03c0 8400 0000 ffff 0333
    return rr != null && rr.equals("BAADwIQAAAD//wMz")
        && Cloud._phasesOut.size() == 1 && Cloud._phasesOut[0] == 0;
}

(:test, :cloudtest)
function cloudMarksTheOrthostaticPhaseBoundaries(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");
    Cloud.go(Cloud.OP_BEGIN, null, null);
    for (var i = 0; i < 3; i++) { Cloud.go(Cloud.OP_BEAT, 1000.0f, true); }
    Cloud.go(Cloud.OP_PHASE, null, null);                       // standing up
    for (var i = 0; i < 2; i++) { Cloud.go(Cloud.OP_BEAT, 878.90625f, true); }
    Cloud.go(Cloud.OP_PHASE, null, null);                       // standing
    for (var i = 0; i < 2; i++) { Cloud.go(Cloud.OP_BEAT, 683.59375f, true); }
    Cloud.go(Cloud.OP_FINISH, null, null);

    var p = Cloud._phasesOut;
    logger.debug("rr = " + Cloud._rr + " phases = " + p);
    return Cloud._rr != null && Cloud._rr.equals("BAAEAAQAA4QDhAK8Arw=")
        && p.size() == 3 && p[0] == 0 && p[1] == 3 && p[2] == 5;
}

(:test, :cloudtest)
function cloudRecordsNothingWhenTheWatchIsNotLinked(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.deleteValue("cloud_token_v1");
    Cloud.go(Cloud.OP_BEGIN, null, null);
    for (var i = 0; i < 30; i++) { Cloud.go(Cloud.OP_BEAT, 1000.0f, true); }
    Cloud.go(Cloud.OP_FINISH, null, null);
    return Cloud._rr == null && !Cloud.isLinked();
}

(:test, :cloudtest)
function cloudUploadsAFullBufferButDropsOneThatOverflows(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");

    Cloud.go(Cloud.OP_BEGIN, null, null);
    for (var i = 0; i < Cloud.MAX_EVENTS; i++) { Cloud.go(Cloud.OP_BEAT, 1000.0f, true); }
    Cloud.go(Cloud.OP_FINISH, null, null);
    var full = Cloud._rr;
    // 640 events * 2 bytes = 1280 bytes -> 1708 base64 characters, the most the
    // server's `rr` field accepts is 24000.
    var fits = full != null && full.length() == 1708;

    Cloud.go(Cloud.OP_BEGIN, null, null);
    for (var i = 0; i < Cloud.MAX_EVENTS + 1; i++) { Cloud.go(Cloud.OP_BEAT, 1000.0f, true); }
    Cloud.go(Cloud.OP_FINISH, null, null);
    logger.debug("full length = " + (full != null ? full.length() : -1));
    return fits && Cloud._rr == null;
}

(:test, :cloudtest)
function cloudTrimsTheTrailingSlashOfTheServerUrl(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test/");
    var trimmed = Cloud.baseUrl().equals("https://api.example.test");
    Properties.setValue("cloudApiBase", "https://api.example.test");
    var plain = Cloud.baseUrl().equals("https://api.example.test");
    Properties.setValue("cloudApiBase", "");
    Storage.setValue("cloud_token_v1", "token");
    var off = !Cloud.isLinked();   // no server URL means the cloud is off
    return trimmed && plain && off;
}

// Helpers live in a `(:test)` module so that, like the tests, they are left out of
// every normal build (a bare helper would be compiled everywhere and fail on the
// watches that have no cloud code).
(:test, :cloudtest)
module CloudTestHelpers {
    function samplePayload(ortho as Boolean) as Dictionary {
        var rec = new HrvModels.DailyRecord();
        rec.date = "2026-03-05";
        rec.ts = 1772688000;
        rec.rmssd = 45.5f;
        rec.lnRmssd = 3.8f;
        rec.rhr = 52.0f;
        rec.sdnn = 40.0f;
        rec.pnn50 = 20.0f;
        rec.artPct = 2.0f;
        rec.score = 6.5f;
        rec.src = "BLE";
        rec.sleep = 4;
        rec.fatigue = 2;
        rec.tags = 1;
        rec.advice = 1;
        rec.ortho = ortho;
        if (ortho) {
            rec.sRmssd = 30.0f;
            rec.sHr = 70.0f;
            rec.pHr = 90;
            rec.dHr = 18.0f;
        }
        var result = new HrvModels.HrvMeasurementResult();
        result.quality = HrvModels.QUALITY_GOOD;
        return Cloud.buildPayload(rec, result, "AAAA");
    }

    function hasExactly(d as Dictionary, keys as Array<String>) as Boolean {
        if (d.size() != keys.size()) {
            return false;
        }
        for (var i = 0; i < keys.size(); i++) {
            if (!d.hasKey(keys[i])) {
                return false;
            }
        }
        return true;
    }
}

(:test, :cloudtest)
function cloudMorningPayloadHasExactlyTheKeysTheServerAccepts(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");
    Cloud._phasesOut = [0] as Array<Number>;
    var p = CloudTestHelpers.samplePayload(false);
    logger.debug("keys = " + p.keys());

    var top = ["started_at", "local_date", "tz_offset_min", "protocol", "app_version",
        "config", "summary", "checkin", "tags", "advice", "rr", "phases"] as Array<String>;
    var config = ["duration_sec", "ortho_phase_sec", "warmup_sec", "artifact_threshold_pct",
        "guided_breathing", "sensor"] as Array<String>;
    var summary = ["rmssd", "ln_rmssd", "rhr", "sdnn", "pnn50", "art_pct", "score",
        "quality"] as Array<String>;
    // Only the answers that were given are sent.
    var checkin = ["sleep", "fatigue"] as Array<String>;

    var cfg = p["config"] as Dictionary;
    return CloudTestHelpers.hasExactly(p, top)
        && CloudTestHelpers.hasExactly(cfg, config)
        && CloudTestHelpers.hasExactly(p["summary"] as Dictionary, summary)
        && CloudTestHelpers.hasExactly(p["checkin"] as Dictionary, checkin)
        && p["started_at"] instanceof Number
        && p["tz_offset_min"] instanceof Number
        && p["protocol"] == 0
        && p["local_date"].equals("2026-03-05")
        && cfg["guided_breathing"] instanceof Boolean
        && (p["summary"] as Dictionary)["rmssd"] instanceof Float
        && (p["phases"] as Array).size() == 1;
}

(:test, :cloudtest)
function cloudOrthostaticPayloadAddsTheStandingFieldsAndPeakHr(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");
    Cloud._phasesOut = [0, 3, 5] as Array<Number>;
    var p = CloudTestHelpers.samplePayload(true);

    var summary = ["rmssd", "ln_rmssd", "rhr", "sdnn", "pnn50", "art_pct", "score", "quality",
        "stand_rmssd", "stand_hr", "peak_hr", "delta_hr"] as Array<String>;
    return p["protocol"] == 1
        && CloudTestHelpers.hasExactly(p["summary"] as Dictionary, summary)
        && p.hasKey("peak_stand_hr") && p["peak_stand_hr"] == 90
        && (p["phases"] as Array).size() == 3;
}

(:test, :cloudtest)
function cloudDropsTheBeatsWhenTheOrthostaticPhasesDoNotAddUp(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");
    Cloud._phasesOut = [0] as Array<Number>;   // one phase recorded for a two-phase test
    var p = CloudTestHelpers.samplePayload(true);
    // The server would answer 422, so the watch sends the summary alone.
    return !p.hasKey("rr") && !p.hasKey("phases") && !p.hasKey("peak_stand_hr")
        && p.hasKey("summary");
}

(:test, :cloudtest)
function cloudKeepsTheNewestTwoPendingReadingsAndUploadsOldestFirst(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");
    Storage.deleteValue("cloud_outbox_v1");
    var rec = new HrvModels.DailyRecord();
    var result = new HrvModels.HrvMeasurementResult();
    var dates = ["2026-03-01", "2026-03-02", "2026-03-03"] as Array<String>;
    for (var i = 0; i < 3; i++) {
        rec.date = dates[i];
        rec.rmssd = 40.0f + i;
        Cloud._rr = null;
        Cloud.go(Cloud.OP_ENQUEUE, rec, result);
    }
    var box = Cloud.readOutbox();
    var capped = box.size() == 2
        && (box[0] as Dictionary)["local_date"].equals("2026-03-02")
        && (box[1] as Dictionary)["local_date"].equals("2026-03-03");

    Cloud.dropOldest();    // what a successful upload does
    var after = Cloud.readOutbox();
    var one = after.size() == 1 && (after[0] as Dictionary)["local_date"].equals("2026-03-03");

    Cloud.dropOldest();
    var none = Cloud.readOutbox().size() == 0 && Storage.getValue("cloud_outbox_v1") == null;
    return capped && one && none;
}

(:test, :cloudtest)
function cloudUnlinkingAlsoForgetsReadingsThatWereNotUploaded(logger as Test.Logger) as Boolean {
    Properties.setValue("cloudApiBase", "https://api.example.test");
    Storage.setValue("cloud_token_v1", "token");
    var rec = new HrvModels.DailyRecord();
    rec.date = "2026-03-04";
    Cloud._rr = null;
    Cloud.go(Cloud.OP_ENQUEUE, rec, new HrvModels.HrvMeasurementResult());
    var queued = Cloud.readOutbox().size() == 1;

    Cloud.clearToken();   // unlinking, or the server revoking the device
    return queued && Cloud.readOutbox().size() == 0 && !Cloud.isLinked();
}

(:test, :cloudtest)
function cloudIgnoresAnUnknownOperation(logger as Test.Logger) as Boolean {
    Cloud.go(99, null, null);
    return true;
}
