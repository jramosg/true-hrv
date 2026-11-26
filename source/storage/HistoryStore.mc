import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

module HistoryStore {
    const STORAGE_KEY = "hrv_history_v1";
    const MAX_RECORDS = 90;

    function formatDateKey(moment as Time.Moment) as String {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return (info.year as Number).format("%04d") + "-" + (info.month as Number).format("%02d") + "-" + (info.day as Number).format("%02d");
    }

    function loadAll() as Array<HrvModels.DailyRecord> {
        var result = [] as Array<HrvModels.DailyRecord>;
        try {
            var raw = Storage.getValue(STORAGE_KEY);
            if (raw instanceof Array) {
                var arr = raw as Array;
                for (var i = 0; i < arr.size(); i++) {
                    if (arr[i] instanceof Dictionary) {
                        result.add(HrvModels.DailyRecord.fromDict(arr[i] as Dictionary));
                    }
                }
            }
        } catch (ex) {
        }
        return result;
    }

    function saveAll(records as Array<HrvModels.DailyRecord>) as Void {
        var raw = [] as Array<Storage.ValueType>;
        var startIdx = 0;
        if (records.size() > MAX_RECORDS) {
            startIdx = records.size() - MAX_RECORDS;
        }
        for (var i = startIdx; i < records.size(); i++) {
            raw.add(records[i].toDict() as Storage.ValueType);
        }
        try {
            Storage.setValue(STORAGE_KEY, raw);
        } catch (ex) {
        }
    }

    function saveRecord(rec as HrvModels.DailyRecord) as Void {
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
        saveAll(all);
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

    function markSynced(dateStr as String) as Void {
        var all = loadAll();
        var changed = false;
        for (var i = 0; i < all.size(); i++) {
            if (all[i].date.equals(dateStr)) {
                all[i].synced = true;
                changed = true;
            }
        }
        if (changed) {
            saveAll(all);
        }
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
