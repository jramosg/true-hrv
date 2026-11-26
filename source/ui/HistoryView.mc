import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class HistoryView extends WatchUi.View {
    private const VISIBLE_ROWS = 4;
    private var _offset as Number = 0;

    public function initialize() {
        View.initialize();
    }

    public function scrollDown() as Void {
        var count = HistoryStore.loadAll().size();
        if (_offset + VISIBLE_ROWS < count) {
            _offset += 1;
            WatchUi.requestUpdate();
        }
    }

    public function scrollUp() as Void {
        if (_offset > 0) {
            _offset -= 1;
            WatchUi.requestUpdate();
        }
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.10f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.HistoryTitle) as String, Graphics.TEXT_JUSTIFY_CENTER);

        var all = HistoryStore.loadAll();
        var count = all.size();
        if (count == 0) {
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.45f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.HistoryEmpty) as String, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        var leftX = (w * 0.14f).toNumber();
        var rightX = (w * 0.86f).toNumber();
        var y = (h * 0.24f).toNumber();
        var rowStep = (h * 0.15f).toNumber();

        for (var i = 0; i < VISIBLE_ROWS; i++) {
            var revIdx = count - 1 - (_offset + i);
            if (revIdx < 0) {
                break;
            }
            var rec = all[revIdx];
            var dotColor = Theme.adviceColor(rec.advice);
            dc.setColor(dotColor, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(leftX, y + 10, 5);

            var shortDate = rec.date;
            if (rec.date.length() >= 10) {
                var sub = rec.date.substring(5, 10);
                if (sub != null) { shortDate = sub; }
            }
            var leftTxt = shortDate;
            if (rec.ortho) { leftTxt += " O"; }
            if (rec.tags != 0) { leftTxt += " #"; }

            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leftX + 12, y, Graphics.FONT_XTINY, leftTxt, Graphics.TEXT_JUSTIFY_LEFT);

            var rightTxt = rec.rmssd.format("%.0f") + "ms " + rec.rhr.format("%.0f") + "bpm";
            if (rec.synced) { rightTxt += " *"; }
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(rightX, y, Graphics.FONT_XTINY, rightTxt, Graphics.TEXT_JUSTIFY_RIGHT);

            y += rowStep;
        }
    }
}
