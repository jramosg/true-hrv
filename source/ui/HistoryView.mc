import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class HistoryView extends WatchUi.View {
    private const VISIBLE_ROWS = 4;
    private var _offset as Number = 0;

    public function initialize() {
        View.initialize();
    }

    public function scrollDown() as Boolean {
        var count = HistoryStore.loadAll().size();
        if (_offset + VISIBLE_ROWS < count) {
            _offset += 1;
            WatchUi.requestUpdate();
            return true;
        }
        return false;
    }

    public function scrollUp() as Boolean {
        if (_offset > 0) {
            _offset -= 1;
            WatchUi.requestUpdate();
            return true;
        }
        return false;
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        Theme.enableAA(dc);

        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var minDim = (w < h) ? w : h;

        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();
        Theme.drawSubtleBorder(dc, cx, cy, minDim);

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.15f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.HistoryTitle) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var all = HistoryStore.loadAll();
        var count = all.size();
        if (count == 0) {
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.48f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.HistoryEmpty) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // The 454 px AMOLED watches get the widest rows (the text is larger there).
        var wide = (minDim >= 400);
        var leftX = (w * (wide ? 0.10f : 0.12f)).toNumber();
        var rightX = (w * (wide ? 0.90f : 0.88f)).toNumber();
        var dotR = minDim / 60;
        var y = (h * 0.30f).toNumber();
        var rowStep = (h * 0.145f).toNumber();

        for (var i = 0; i < VISIBLE_ROWS; i++) {
            var revIdx = count - 1 - (_offset + i);
            if (revIdx < 0) {
                break;
            }
            var rec = all[revIdx];
            var dotColor = Theme.adviceColor(rec.advice);
            dc.setColor(Theme.adviceHalo(rec.advice), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(leftX + 3, y, dotR + 3);
            dc.setColor(dotColor, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(leftX + 3, y, dotR);

            var shortDate = rec.date;
            if (rec.date.length() >= 10) {
                var sub = rec.date.substring(5, 10);
                if (sub != null) { shortDate = sub; }
            }
            var leftTxt = shortDate;
            if (rec.ortho) { leftTxt += " O"; }
            if (rec.tags != 0) { leftTxt += rec.ortho ? "#" : " #"; }

            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leftX + 16, y, Graphics.FONT_XTINY, leftTxt,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

            var rightTxt = rec.rmssd.format("%.0f") + "ms " + rec.rhr.format("%.0f") + "bpm";
            if (rec.synced) { rightTxt += " *"; }
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(rightX, y, Graphics.FONT_XTINY, rightTxt,
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);

            if (i < VISIBLE_ROWS - 1 && revIdx > 0) {
                Theme.drawDivider(dc, leftX, rightX, y + (rowStep / 2));
            }
            y += rowStep;
        }
    }
}
