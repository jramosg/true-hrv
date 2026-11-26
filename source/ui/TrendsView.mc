import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class TrendsView extends WatchUi.View {
    public function initialize() {
        View.initialize();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.09f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.TrendsTitle) as String, Graphics.TEXT_JUSTIFY_CENTER);

        var recent = HistoryStore.getRecent(14);
        var all = HistoryStore.loadAll();
        var status = BaselineEngine.computeLatestStatus(all);

        if (recent.size() < 2 || status == null) {
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.45f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.TrendsNoData) as String, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        // Chart bounds
        var chartX = (w * 0.16f).toNumber();
        var chartW = (w * 0.68f).toNumber();
        var chartY = (h * 0.24f).toNumber();
        var chartH = (h * 0.48f).toNumber();

        // Compute Y range covering points + SWC band
        var minVal = status.swcLow - 0.15f;
        var maxVal = status.swcHigh + 0.15f;
        for (var i = 0; i < recent.size(); i++) {
            var v = recent[i].lnRmssd;
            if (v < minVal) { minVal = v - 0.10f; }
            if (v > maxVal) { maxVal = v + 0.10f; }
        }
        var span = maxVal - minVal;
        if (span < 0.2f) { span = 0.2f; }

        // Shaded 60d normal range band
        var bandTop = valueToY(status.swcHigh, minVal, span, chartY, chartH);
        var bandBot = valueToY(status.swcLow, minVal, span, chartY, chartH);
        if (bandBot < bandTop + 4) { bandBot = bandTop + 4; }
        dc.setColor(0x14332A, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(chartX, bandTop, chartW, bandBot - bandTop);

        // Plot 7d rolling polyline + daily points
        var n = recent.size();
        var prevX = 0;
        var prevY = 0;
        for (var i = 0; i < n; i++) {
            var x = chartX + ((n > 1) ? ((i * chartW) / (n - 1)) : (chartW / 2));

            // Rolling 7-point avg up to index i
            var sum7 = 0.0f;
            var cnt7 = 0;
            var startK = (i - 6 > 0) ? (i - 6) : 0;
            for (var k = startK; k <= i; k++) {
                if (recent[k].rmssd > 0.0f) {
                    sum7 += recent[k].lnRmssd;
                    cnt7 += 1;
                }
            }
            var avg7 = (cnt7 > 0) ? (sum7 / cnt7.toFloat()) : recent[i].lnRmssd;
            var lineY = valueToY(avg7, minVal, span, chartY, chartH);

            if (i > 0) {
                dc.setPenWidth(2);
                dc.setColor(Theme.BLUE, Graphics.COLOR_TRANSPARENT);
                dc.drawLine(prevX, prevY, x, lineY);
            }
            prevX = x;
            prevY = lineY;

            var ptY = valueToY(recent[i].lnRmssd, minVal, span, chartY, chartH);
            dc.setColor(Theme.adviceColor(recent[i].advice), Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, ptY, 4);
        }

        // Footer
        var footer = (WatchUi.loadResource(Rez.Strings.TrendsBase7d) as String) + ": " + status.baseline7d.format("%.2f") +
            "  •  " + (WatchUi.loadResource(Rez.Strings.TrendsRange) as String) + ": " +
            status.swcLow.format("%.2f") + "-" + status.swcHigh.format("%.2f");
        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.78f).toNumber(), Graphics.FONT_XTINY, footer, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function valueToY(val as Float, minVal as Float, span as Float, chartY as Number, chartH as Number) as Number {
        var frac = (val - minVal) / span;
        if (frac < 0.0f) { frac = 0.0f; }
        if (frac > 1.0f) { frac = 1.0f; }
        return chartY + chartH - (frac * chartH.toFloat()).toNumber();
    }
}
