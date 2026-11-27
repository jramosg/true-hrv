import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

module HistoryStore {
    const STORAGE_KEY = "hrv_history_v1";
    const GLANCE_KEY = "hrv_glance_v1";
    const MAX_RECORDS = 75;

    function formatDateKey(moment as Time.Moment) as String {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return (info.year as Number).format("%04d") + "-" + (info.month as Number).format("%02d") + "-" + (info.day as Number).format("%02d");
    }

    function dateKeyToTimestamp(dateStr as String) as Number {
        if (dateStr.length() < 10) {
            return 0;
        }
        var dash1 = dateStr.substring(4, 5);
        var dash2 = dateStr.substring(7, 8);
        if (dash1 == null || dash2 == null || !dash1.equals("-") || !dash2.equals("-")) {
            return 0;
        }
        var ySub = dateStr.substring(0, 4);
        var mSub = dateStr.substring(5, 7);
        var dSub = dateStr.substring(8, 10);
        if (ySub == null || mSub == null || dSub == null) {
            return 0;
        }
        var y = ySub.toNumber();
        var m = mSub.toNumber();
        var d = dSub.toNumber();
        if (y == null || m == null || d == null || y < 1970 || m < 1 || m > 12 || d < 1 || d > 31) {
            return 0;
        }
        try {
            var utc7 = Gregorian.moment({
                :year => y,
                :month => m,
                :day => d,
                :hour => 7,
                :minute => 0,
                :second => 0
            });
            var tzOffset = System.getClockTime().timeZoneOffset;
            return utc7.value() - tzOffset;
        } catch (ex) {
            return 0;
        }
    }

    function hasDate(records as Array<HrvModels.DailyRecord>, dateStr as String) as Boolean {
        for (var i = 0; i < records.size(); i++) {
            if (records[i].date.equals(dateStr)) {
                return true;
            }
        }
        return false;
    }

    function hasDateKey(dates as Array<String>, dateStr as String) as Boolean {
        for (var i = 0; i < dates.size(); i++) {
            if (dates[i].equals(dateStr)) {
                return true;
            }
        }
        return false;
    }

    function mergeImportedRecords(imported as Array<HrvModels.DailyRecord>) as Number {
        if (imported.size() == 0) {
            return 0;
        }
        var existing = loadAll();
        var merged = [] as Array<HrvModels.DailyRecord>;
        for (var i = 0; i < existing.size(); i++) {
            merged.add(existing[i]);
        }
        var addedDates = [] as Array<String>;
        for (var i = 0; i < imported.size(); i++) {
            var rec = imported[i];
            if (rec.date.length() >= 10 && rec.rmssd > 0.0f && !hasDate(merged, rec.date)) {
                merged.add(rec);
                addedDates.add(rec.date);
            }
        }
        var added = addedDates.size();
        if (added == 0) {
            return 0;
        }
        sortByTimestamp(merged);
        if (merged.size() > MAX_RECORDS) {
            var trimmed = [] as Array<HrvModels.DailyRecord>;
            var startIdx = merged.size() - MAX_RECORDS;
            for (var i = startIdx; i < merged.size(); i++) {
                trimmed.add(merged[i]);
            }
            merged = trimmed;
        }
        var prefix = [] as Array<HrvModels.DailyRecord>;
        for (var i = 0; i < merged.size(); i++) {
            var cur = merged[i];
            if (cur.src.equals(HrvModels.SRC_RESTORED) && hasDateKey(addedDates, cur.date)) {
                var status = BaselineEngine.evaluate(cur, prefix);
                cur.advice = status.adviceCode;
            }
            prefix.add(cur);
        }
        if (!saveAll(merged)) {
            return -1;
        }
        return added;
    }

    function loadAll() as Array<HrvModels.DailyRecord> {
        var result = [] as Array<HrvModels.DailyRecord>;
        try {
            var raw = Storage.getValue(STORAGE_KEY);
            if (raw instanceof Array) {
                var arr = raw as Array;
                for (var i = 0; i < arr.size(); i++) {
                    var item = arr[i];
                    if (item instanceof Array) {
                        result.add(HrvModels.DailyRecord.fromCompact(item as Array<Object?>));
                    } else if (item instanceof Dictionary) {
                        result.add(HrvModels.DailyRecord.fromDict(item as Dictionary<Object, Object?>));
                    }
                }
            }
        } catch (ex) {
        }
        return result;
    }

    function writeGlanceSummary(rec as HrvModels.DailyRecord) as Void {
        try {
            var glance = {
                "rmssd" => rec.rmssd,
                "score" => rec.score,
                "advice" => rec.advice
            } as Dictionary<String, Storage.ValueType>;
            Storage.setValue(GLANCE_KEY, glance);
        } catch (ex) {
        }
    }

    function ensureGlanceSeeded() as Void {
        if (Storage.getValue(GLANCE_KEY) != null) {
            return;
        }
        var latest = getLatest();
        if (latest != null) {
            writeGlanceSummary(latest);
        }
    }

    function saveAll(records as Array<HrvModels.DailyRecord>) as Boolean {
        var raw = [] as Array<Storage.ValueType>;
        var startIdx = 0;
        if (records.size() > MAX_RECORDS) {
            startIdx = records.size() - MAX_RECORDS;
        }
        for (var i = startIdx; i < records.size(); i++) {
            raw.add(records[i].toCompact() as Storage.ValueType);
        }
        try {
            Storage.setValue(STORAGE_KEY, raw);
            if (records.size() > 0) {
                writeGlanceSummary(records[records.size() - 1]);
            }
            return true;
        } catch (ex) {
            return false;
        }
    }

    function saveRecord(rec as HrvModels.DailyRecord) as Boolean {
        var all = loadAll();
        var replaced = false;
        for (var i = 0; i < all.size(); i++) {
            if (all[i].date.equals(rec.date)) {
                all[i] = rec;
                replaced = true;
                break;
            }
        }
        if (!replaced) {
            all.add(rec);
        }
        sortByTimestamp(all);
        return saveAll(all);
    }

    function getLatest() as HrvModels.DailyRecord? {
        var all = loadAll();
        if (all.size() == 0) {
            return null;
        }
        return all[all.size() - 1];
    }

    function getRecent(days as Number) as Array<HrvModels.DailyRecord> {
        var all = loadAll();
        var count = all.size();
        if (count <= days) {
            return all;
        }
        var slice = [] as Array<HrvModels.DailyRecord>;
        for (var i = count - days; i < count; i++) {
            slice.add(all[i]);
        }
        return slice;
    }

    function markSynced(dateStr as String) as Boolean {
        var all = loadAll();
        var changed = false;
        for (var i = 0; i < all.size(); i++) {
            if (all[i].date.equals(dateStr)) {
                all[i].synced = true;
                changed = true;
            }
        }
        if (changed) {
            return saveAll(all);
        }
        return true;
    }

    function getUnsynced() as Array<HrvModels.DailyRecord> {
        var all = loadAll();
        var pending = [] as Array<HrvModels.DailyRecord>;
        for (var i = 0; i < all.size(); i++) {
            if (!all[i].synced) {
                pending.add(all[i]);
            }
        }
        return pending;
    }

    function sortByTimestamp(records as Array<HrvModels.DailyRecord>) as Void {
        var n = records.size();
        for (var i = 0; i < n - 1; i++) {
            for (var j = 0; j < n - i - 1; j++) {
                if (records[j].ts > records[j + 1].ts) {
                    var tmp = records[j];
                    records[j] = records[j + 1];
                    records[j + 1] = tmp;
                }
            }
        }
    }
}
