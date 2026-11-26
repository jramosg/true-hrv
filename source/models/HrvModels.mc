import Toybox.Lang;

module HrvModels {
    // Test protocols
    const PROTOCOL_MORNING = 0;
    const PROTOCOL_ORTHO = 1;

    // Readiness advice levels
    const ADVICE_BUILDING = 0;
    const ADVICE_GREEN = 1;
    const ADVICE_AMBER = 2;
    const ADVICE_RED = 3;

    // Signal quality levels
    const QUALITY_GOOD = 0;
    const QUALITY_FAIR = 1;
    const QUALITY_POOR = 2;

    // Sensor protocol modes
    const SENSOR_AUTO = 0;
    const SENSOR_ANT = 1;
    const SENSOR_BLE = 2;

    // Sensor source identifiers
    const SRC_ANT = "ANT+";
    const SRC_BLE = "BLE";

    // Lifestyle tag bitmasks
    const TAG_ALCOHOL = 1;
    const TAG_TRAVEL = 2;
    const TAG_SICK = 4;
    const TAG_HARD_TRAIN = 8;
    const TAG_LATE_MEAL = 16;
    const TAG_CAFFEINE = 32;
    const TAG_INJURY = 64;
    const TAG_CYCLE = 128;

    function formatTagsShort(tags as Number) as String {
        if (tags == 0) {
            return "";
        }
        var parts = [] as Array<String>;
        if ((tags & TAG_ALCOHOL) != 0) { parts.add("Alc"); }
        if ((tags & TAG_SICK) != 0) { parts.add("Sick"); }
        if ((tags & TAG_TRAVEL) != 0) { parts.add("Trv"); }
        if ((tags & TAG_HARD_TRAIN) != 0) { parts.add("Hard"); }
        if ((tags & TAG_LATE_MEAL) != 0) { parts.add("Meal"); }
        if ((tags & TAG_CAFFEINE) != 0) { parts.add("Caff"); }
        if ((tags & TAG_INJURY) != 0) { parts.add("Inj"); }
        if ((tags & TAG_CYCLE) != 0) { parts.add("Cyc"); }
        var out = "";
        for (var i = 0; i < parts.size(); i++) {
            if (i > 0) { out += ","; }
            out += parts[i];
        }
        return out;
    }

    function formatTagsFull(tags as Number) as String {
        if (tags == 0) {
            return "";
        }
        var parts = [] as Array<String>;
        if ((tags & TAG_ALCOHOL) != 0) { parts.add("Alcohol"); }
        if ((tags & TAG_SICK) != 0) { parts.add("Sick"); }
        if ((tags & TAG_TRAVEL) != 0) { parts.add("Travel"); }
        if ((tags & TAG_HARD_TRAIN) != 0) { parts.add("Hard Session"); }
        if ((tags & TAG_LATE_MEAL) != 0) { parts.add("Late Meal"); }
        if ((tags & TAG_CAFFEINE) != 0) { parts.add("Late Caffeine"); }
        if ((tags & TAG_INJURY) != 0) { parts.add("Injury"); }
        if ((tags & TAG_CYCLE) != 0) { parts.add("Cycle"); }
        var out = "";
        for (var i = 0; i < parts.size(); i++) {
            if (i > 0) { out += ", "; }
            out += parts[i];
        }
        return out;
    }

    // Baseline reason codes
    const REASON_BUILDING = 0;
    const REASON_NORMAL = 1;
    const REASON_ACUTE_DROP = 2;
    const REASON_TREND_DROP = 3;
    const REASON_SEVERE_DROP = 4;
    const REASON_ELEVATED_RHR = 5;
    const REASON_SICK_FLAG = 6;
    const REASON_HIGH_FATIGUE = 7;
    const REASON_ORTHO_STRESS = 8;

    class HrvMeasurementResult {
        public var rmssd as Float = 0.0f;
        public var lnRmssd as Float = 0.0f;
        public var score as Float = 1.0f;
        public var rhr as Float = 0.0f;
        public var sdnn as Float = 0.0f;
        public var pnn50 as Float = 0.0f;
        public var meanRr as Float = 0.0f;
        public var minHr as Number = 0;
        public var maxHr as Number = 0;
        public var totalBeats as Number = 0;
        public var validBeats as Number = 0;
        public var artifactCount as Number = 0;
        public var artifactPct as Float = 0.0f;
        public var quality as Number = QUALITY_POOR;
        public var durationSec as Number = 60;
        public var sensorType as String = SRC_ANT;
        public var sensorName as String = "";

        // Orthostatic fields
        public var isOrthostatic as Boolean = false;
        public var standRmssd as Float = 0.0f;
        public var standLnRmssd as Float = 0.0f;
        public var standHr as Float = 0.0f;
        public var peakStandHr as Number = 0;
        public var orthoDeltaHr as Float = 0.0f;
        public var orthoRmssdRatio as Float = 0.0f;

        public function initialize() {
        }
    }

    class BaselineStatus {
        public var adviceCode as Number = ADVICE_BUILDING;
        public var daysCollected as Number = 0;
        public var baseline7d as Float = 0.0f;
        public var rhr7d as Float = 0.0f;
        public var mean60d as Float = 0.0f;
        public var sd60d as Float = 0.0f;
        public var swcLow as Float = 0.0f;
        public var swcHigh as Float = 0.0f;
        public var severeLow as Float = 0.0f;
        public var rhrMean60d as Float = 0.0f;
        public var rhrSd60d as Float = 0.0f;
        public var todayLn as Float = 0.0f;
        public var todayRhr as Float = 0.0f;
        public var deltaFromBaselinePct as Float = 0.0f;
        public var reasonCode as Number = REASON_BUILDING;

        public function initialize() {
        }
    }

    class DailyRecord {
        public var date as String = "";
        public var ts as Number = 0;
        public var rmssd as Float = 0.0f;
        public var lnRmssd as Float = 0.0f;
        public var score as Float = 1.0f;
        public var rhr as Float = 0.0f;
        public var sdnn as Float = 0.0f;
        public var pnn50 as Float = 0.0f;
        public var artPct as Float = 0.0f;
        public var dur as Number = 60;
        public var src as String = "";
        public var sleep as Number = 0;
        public var fatigue as Number = 0;
        public var soreness as Number = 0;
        public var stress as Number = 0;
        public var cond as Number = 0;
        public var tags as Number = 0;
        public var advice as Number = ADVICE_BUILDING;
        public var synced as Boolean = false;

        // Orthostatic fields
        public var ortho as Boolean = false;
        public var sRmssd as Float = 0.0f;
        public var sHr as Float = 0.0f;
        public var pHr as Number = 0;
        public var dHr as Float = 0.0f;

        public function initialize() {
        }

        public function toDict() as Dictionary {
            return {
                "date" => date,
                "ts" => ts,
                "rmssd" => rmssd,
                "lnRmssd" => lnRmssd,
                "score" => score,
                "rhr" => rhr,
                "sdnn" => sdnn,
                "pnn50" => pnn50,
                "artPct" => artPct,
                "dur" => dur,
                "src" => src,
                "sleep" => sleep,
                "fatigue" => fatigue,
                "soreness" => soreness,
                "stress" => stress,
                "cond" => cond,
                "tags" => tags,
                "advice" => advice,
                "synced" => synced,
                "ortho" => ortho,
                "sRmssd" => sRmssd,
                "sHr" => sHr,
                "pHr" => pHr,
                "dHr" => dHr
            };
        }

        public static function fromDict(d as Dictionary) as DailyRecord {
            var r = new DailyRecord();
            r.date = getStr(d, "date", "");
            r.ts = getNum(d, "ts", 0);
            r.rmssd = getFloat(d, "rmssd", 0.0f);
            r.lnRmssd = getFloat(d, "lnRmssd", 0.0f);
            r.score = getFloat(d, "score", 1.0f);
            r.rhr = getFloat(d, "rhr", 0.0f);
            r.sdnn = getFloat(d, "sdnn", 0.0f);
            r.pnn50 = getFloat(d, "pnn50", 0.0f);
            r.artPct = getFloat(d, "artPct", 0.0f);
            r.dur = getNum(d, "dur", 60);
            r.src = getStr(d, "src", "");
            r.sleep = getNum(d, "sleep", 0);
            r.fatigue = getNum(d, "fatigue", 0);
            r.soreness = getNum(d, "soreness", 0);
            r.stress = getNum(d, "stress", 0);
            r.cond = getNum(d, "cond", 0);
            r.tags = getNum(d, "tags", 0);
            r.advice = getNum(d, "advice", ADVICE_BUILDING);
            r.synced = getBool(d, "synced", false);
            r.ortho = getBool(d, "ortho", false);
            r.sRmssd = getFloat(d, "sRmssd", 0.0f);
            r.sHr = getFloat(d, "sHr", 0.0f);
            r.pHr = getNum(d, "pHr", 0);
            r.dHr = getFloat(d, "dHr", 0.0f);
            return r;
        }

        private static function getStr(d as Dictionary, k as String, def as String) as String {
            var v = d.get(k);
            return (v instanceof String) ? (v as String) : def;
        }

        private static function getNum(d as Dictionary, k as String, def as Number) as Number {
            var v = d.get(k);
            if (v instanceof Number) {
                return v as Number;
            }
            if (v instanceof Float) {
                return (v as Float).toNumber();
            }
            return def;
        }

        private static function getFloat(d as Dictionary, k as String, def as Float) as Float {
            var v = d.get(k);
            if (v instanceof Float) {
                return v as Float;
            }
            if (v instanceof Number) {
                return (v as Number).toFloat();
            }
            return def;
        }

        private static function getBool(d as Dictionary, k as String, def as Boolean) as Boolean {
            var v = d.get(k);
            return (v instanceof Boolean) ? (v as Boolean) : def;
        }
    }
}
