import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.StringUtil;
import Toybox.System;

class IntervalsSync {
    private const MAX_BATCH = 15;
    private var _pendingDate as String = "";
    private var _callback as Method? = null;
    private var _batchMode as Boolean = false;
    private var _batchCount as Number = 0;
    private var _inFlight as Boolean = false;

    public function initialize() {
    }

    public function syncRecord(rec as HrvModels.DailyRecord, callback as Method?) as Boolean {
        if (_inFlight) {
            return false;
        }
        _batchCount = 0;
        return startUpload(rec, callback, false);
    }

    public function syncNextUnsynced(callback as Method?) as Number {
        if (_inFlight) {
            return 1;
        }
        var pending = HistoryStore.getUnsynced();
        if (pending.size() == 0) {
            return 0;
        }
        _batchCount = 0;
        var target = pending[pending.size() - 1];
        if (startUpload(target, callback, true)) {
            return pending.size();
        }
        return -1;
    }

    private function sanitizeAthleteId(rawId as String) as String {
        var chars = rawId.toCharArray();
        var clean = "";
        for (var i = 0; i < chars.size(); i++) {
            var code = chars[i].toNumber();
            var ok = (code >= 48 && code <= 57) || (code >= 65 && code <= 90) || (code >= 97 && code <= 122);
            if (ok) {
                clean += chars[i].toString();
            }
        }
        return (clean.length() > 0) ? clean : "0";
    }

    private function startUpload(rec as HrvModels.DailyRecord, callback as Method?, batchMode as Boolean) as Boolean {
        if (!AppConfig.isIntervalsEnabled()) {
            return false;
        }
        var apiKey = AppConfig.getIntervalsApiKey();
        if (apiKey.length() == 0) {
            return false;
        }
        var devSettings = System.getDeviceSettings();
        if (!devSettings.phoneConnected) {
            return false;
        }

        var athleteId = sanitizeAthleteId(AppConfig.getIntervalsAthleteId());
        var url = "https://intervals.icu/api/v1/athlete/" + athleteId + "/wellness/" + rec.date;

        var rawCreds = "API_KEY:" + apiKey;
        var b64 = StringUtil.convertEncodedString(rawCreds, {
            :fromRepresentation => StringUtil.REPRESENTATION_STRING_PLAIN_TEXT,
            :toRepresentation => StringUtil.REPRESENTATION_STRING_BASE64
        });

        var readiness = Math.round(rec.score * 10.0f).toNumber();
        if (readiness < 10) {
            readiness = 10;
        } else if (readiness > 100) {
            readiness = 100;
        }

        var payload = {
            "hrv" => Math.round(rec.rmssd).toNumber(),
            "hrvSDNN" => Math.round(rec.sdnn).toNumber(),
            "restingHR" => Math.round(rec.rhr).toNumber(),
            "readiness" => readiness
        } as Dictionary<Object, Object>;

        if (rec.sleep > 0) {
            payload.put("sleepQuality", mapInverseTo4(rec.sleep));
        }
        if (rec.fatigue > 0) {
            payload.put("fatigue", mapDirectTo4(rec.fatigue));
        }
        if (rec.soreness > 0) {
            payload.put("soreness", mapDirectTo4(rec.soreness));
        }
        if (rec.stress > 0) {
            payload.put("stress", mapDirectTo4(rec.stress));
        }
        var comments = "";
        if (rec.ortho) {
            comments = "TrueHRV Ortho: Sup " + rec.rmssd.format("%.0f") + "ms/" + rec.rhr.format("%.0f") +
                "bpm | Stand " + rec.sRmssd.format("%.0f") + "ms/" + rec.sHr.format("%.0f") +
                "bpm | Peak " + rec.pHr.toString() + "bpm | dHR +" + rec.dHr.format("%.0f");
        }
        var tagsText = HrvModels.formatTagsFull(rec.tags);
        if (tagsText.length() > 0) {
            if (comments.length() > 0) {
                comments += " | ";
            }
            comments += "Tags: " + tagsText;
        }
        if (comments.length() > 0) {
            payload.put("comments", comments);
        }

        _pendingDate = rec.date;
        _callback = callback;
        _batchMode = batchMode;

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_PUT,
            :headers => {
                "Authorization" => "Basic " + b64,
                "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };

        _inFlight = true;
        try {
            Communications.makeWebRequest(url, payload, options, method(:onWebResponse));
            return true;
        } catch (ex) {
            _inFlight = false;
            _batchMode = false;
            _pendingDate = "";
            return false;
        }
    }

    public function onWebResponse(responseCode as Number, data as Dictionary or String or Null) as Void {
        var pendingDate = _pendingDate;
        _pendingDate = "";
        _inFlight = false;

        var ok = (responseCode == 200 || responseCode == 201 || responseCode == 204);
        var marked = true;
        if (ok && pendingDate.length() > 0) {
            marked = HistoryStore.markSynced(pendingDate);
        }

        _batchCount += 1;
        if (ok && marked && _batchMode && _batchCount < MAX_BATCH) {
            var remaining = HistoryStore.getUnsynced();
            if (remaining.size() > 0) {
                var nextRec = remaining[remaining.size() - 1];
                if (!nextRec.date.equals(pendingDate) && startUpload(nextRec, _callback, true)) {
                    return;
                }
            }
        }

        _batchMode = false;
        var cb = _callback;
        if (cb != null) {
            cb.invoke(ok);
        }
    }

    // Sleep: 5(Great)->1, 4(Good)->2, 3(Avg)->3, 1..2(Poor)->4
    private function mapInverseTo4(val5 as Number) as Number {
        if (val5 >= 5) { return 1; }
        if (val5 == 4) { return 2; }
        if (val5 == 3) { return 3; }
        return 4;
    }

    // Fatigue/Soreness/Stress: 1->1(Low), 2->2(Avg), 3->3(High), 4..5->4(Extreme)
    private function mapDirectTo4(val5 as Number) as Number {
        if (val5 <= 1) { return 1; }
        if (val5 == 2) { return 2; }
        if (val5 == 3) { return 3; }
        return 4;
    }
}
