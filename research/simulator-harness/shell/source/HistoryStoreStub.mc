import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Minimal link shim for HrvModels.DailyRecord.fromResult in standalone ValSim builds.
module HistoryStore {
    function formatDateKey(moment as Time.Moment) as String {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return (info.year as Number).format("%04d") + "-"
            + (info.month as Number).format("%02d") + "-"
            + (info.day as Number).format("%02d");
    }
}
