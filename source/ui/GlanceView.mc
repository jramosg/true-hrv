import Toybox.Application.Storage;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

(:glance)
class TrueHrvGlanceView extends WatchUi.GlanceView {
    public function initialize() {
        GlanceView.initialize();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var titleColor = 0x00E5FF;
        var dotColor = 0x29B6F6;
        var subtitle = "Ready to measure";

        try {
            var raw = Storage.getValue("hrv_history_v1");
            if (raw instanceof Array) {
                var arr = raw as Array;
                if (arr.size() > 0 && arr[arr.size() - 1] instanceof Dictionary) {
                    var last = arr[arr.size() - 1] as Dictionary;
                    var rmssdObj = last.get("rmssd");
                    var scoreObj = last.get("score");
                    var advObj = last.get("advice");
                    var rmssd = (rmssdObj instanceof Float) ? (rmssdObj as Float) : ((rmssdObj instanceof Number) ? (rmssdObj as Number).toFloat() : 0.0f);
                    var score = (scoreObj instanceof Float) ? (scoreObj as Float) : ((scoreObj instanceof Number) ? (scoreObj as Number).toFloat() : 0.0f);
                    var adv = (advObj instanceof Number) ? (advObj as Number) : 0;

                    if (adv == 1) { dotColor = 0x00E676; }
                    else if (adv == 2) { dotColor = 0xFFB300; }
                    else if (adv == 3) { dotColor = 0xFF5252; }
                    else { dotColor = 0x29B6F6; }

                    subtitle = rmssd.format("%.0f") + " ms  •  " + score.format("%.1f") + "/10";
                }
            }
        } catch (ex) {
        }

        dc.setColor(titleColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(6, (h * 0.14f).toNumber(), Graphics.FONT_XTINY, "TrueHRV", Graphics.TEXT_JUSTIFY_LEFT);

        dc.setColor(dotColor, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(12, (h * 0.66f).toNumber(), 6);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(26, (h * 0.50f).toNumber(), Graphics.FONT_SMALL, subtitle, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
