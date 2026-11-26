import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    public function initialize() {
        View.initialize();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var minDim = (w < h) ? w : h;

        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();

        var history = HistoryStore.loadAll();
        var status = BaselineEngine.computeLatestStatus(history);
        var latest = (history.size() > 0) ? history[history.size() - 1] : null;

        var ringColor = (status != null) ? Theme.adviceColor(status.adviceCode) : Theme.BLUE;
        var ringProgress = (latest != null) ? (latest.score / 10.0f) : 0.25f;
        Theme.drawProgressRing(dc, cx, cy, (minDim / 2) - 4, 5, ringProgress, ringColor);

        // Protocol pill at top
        var isOrtho = (AppConfig.getProtocolType() == HrvModels.PROTOCOL_ORTHO);
        var protoLabel = isOrtho
            ? (WatchUi.loadResource(Rez.Strings.ProtoOrthoShort) as String)
            : (WatchUi.loadResource(Rez.Strings.ProtoMorningShort) as String);

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.11f).toNumber(), Graphics.FONT_XTINY, "TrueHRV • " + protoLabel, Graphics.TEXT_JUSTIFY_CENTER);

        if (latest == null || status == null) {
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.36f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.HomeNoData) as String, Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.50f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.HomeNoDataSub) as String, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            // Headline readiness state
            dc.setColor(ringColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.21f).toNumber(), Graphics.FONT_XTINY, Theme.adviceTitle(status.adviceCode), Graphics.TEXT_JUSTIFY_CENTER);

            // Primary rMSSD value
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.31f).toNumber(), Graphics.FONT_NUMBER_MILD, latest.rmssd.format("%.0f") + " ms", Graphics.TEXT_JUSTIFY_CENTER);

            // Score + RHR row
            var subLine = latest.score.format("%.1f") + "/10  •  " + latest.rhr.format("%.0f") + " bpm";
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.52f).toNumber(), Graphics.FONT_XTINY, subLine, Graphics.TEXT_JUSTIFY_CENTER);

            // 7d baseline vs 60d normal range bar
            drawBaselineBar(dc, w, h, status);
        }

        // Bottom Start Cue
        dc.setColor(Theme.GREEN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.80f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.HomeStartCue) as String, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawBaselineBar(dc as Graphics.Dc, w as Number, h as Number, status as HrvModels.BaselineStatus) as Void {
        var barW = (w * 0.62f).toNumber();
        var barX = (w - barW) / 2;
        var barY = (h * 0.66f).toNumber();
        var barH = 8;

        dc.setColor(Theme.TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(barX, barY, barW, barH, 4);

        // Normal range centered in middle 50% of gauge (0.25..0.75)
        var normX = barX + (barW * 0.25f).toNumber();
        var normW = (barW * 0.50f).toNumber();
        dc.setColor(0x1B4D3E, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(normX, barY, normW, barH);

        // Map today's lnRmssd relative to normal range
        var span = status.swcHigh - status.swcLow;
        if (span < 0.05f) {
            span = 0.05f;
        }
        var rel = (status.baseline7d - status.swcLow) / span; // 0 = swcLow, 1 = swcHigh
        var posFrac = 0.25f + (rel * 0.50f);
        if (posFrac < 0.05f) { posFrac = 0.05f; }
        if (posFrac > 0.95f) { posFrac = 0.95f; }

        var markerX = barX + (barW * posFrac).toNumber();
        dc.setColor(Theme.adviceColor(status.adviceCode), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(markerX, barY + (barH / 2), 6);

        var daysTxt = (WatchUi.loadResource(Rez.Strings.HomeBaselineLabel) as String) + ": " +
            status.baseline7d.format("%.2f") + " (" + status.daysCollected.toString() + "d)";
        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, barY + 12, Graphics.FONT_XTINY, daysTxt, Graphics.TEXT_JUSTIFY_CENTER);
    }
}
