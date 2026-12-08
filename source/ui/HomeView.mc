import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

class HomeView extends WatchUi.View {
    public function initialize() {
        View.initialize();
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

        var history = HistoryStore.loadAll();
        var status = BaselineEngine.computeLatestStatus(history);
        var latest = (history.size() > 0) ? history[history.size() - 1] : null;

        var ringColor = (status != null) ? Theme.adviceColor(status.adviceCode) : Theme.BLUE;
        var ringProgress = (latest != null) ? (latest.score / 10.0f) : 0.25f;
        var penW = (minDim * 0.032f).toNumber();
        if (penW < 6) { penW = 6; }
        Theme.drawProgressRing(dc, cx, cy, (minDim / 2) - penW, penW, ringProgress, ringColor);

        // Top cyan header
        var isOrtho = (AppConfig.getProtocolType() == HrvModels.PROTOCOL_ORTHO);
        var protoLabel = isOrtho
            ? (WatchUi.loadResource(Rez.Strings.ProtoOrthoShort) as String)
            : (WatchUi.loadResource(Rez.Strings.ProtoMorningShort) as String);

        // The 454 px AMOLED watches only have room for the protocol label here.
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        var headerY = (h * 0.15f).toNumber();
        dc.drawText(cx, headerY, Graphics.FONT_XTINY,
            (minDim >= 400) ? protoLabel : Theme.fitText(
                dc, "TrueHRV • " + protoLabel, protoLabel,
                Graphics.FONT_XTINY, headerY),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (latest == null || status == null) {
            Theme.drawEcgPulse(dc, cx, (h * 0.38f).toNumber(), (w * 0.56f).toNumber(), (h * 0.09f).toNumber(), Theme.GREEN);

            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.55f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.HomeNoData) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            var subY = (h * 0.67f).toNumber();
            dc.drawText(cx, subY, Graphics.FONT_XTINY,
                Theme.fitText(
                    dc, WatchUi.loadResource(Rez.Strings.HomeNoDataSub) as String,
                    WatchUi.loadResource(Rez.Strings.HomeNoDataSubShort) as String,
                    Graphics.FONT_XTINY, subY),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            // Readiness headline
            dc.setColor(ringColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.24f).toNumber(), Graphics.FONT_XTINY, Theme.adviceTitle(status.adviceCode),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            // Hero metric: large digit + crisp " ms"
            Theme.drawHeroMetric(
                dc, cx, (h * 0.38f).toNumber(),
                latest.rmssd.format("%.0f"), " ms",
                Theme.TEXT, Theme.TEXT, minDim
            );

            // Score + RHR row
            var subLine = latest.score.format("%.1f") + "/10  •  " + latest.rhr.format("%.0f") + " bpm";
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.52f).toNumber(), Graphics.FONT_XTINY, subLine,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            // 7d baseline vs 60d normal range bar
            drawBaselineBar(dc, w, h, minDim, status);

            // 14-day consistency indicator (amber when < 5 of last 7 days).
            // Watches that keep fewer than 14 records show the last 7 days.
            var todayKey = HistoryStore.formatDateKey(Time.now());
            var consistency = InsightsEngine.computeConsistency(history, todayKey);
            var shortWin = (HistoryStore.maxRecords() < InsightsEngine.CONSISTENCY_WINDOW_DAYS);
            var consTxt = (shortWin ? consistency.days7 : consistency.days14).toString() + "/" +
                (shortWin ? InsightsEngine.CONSISTENCY_RECENT_DAYS : InsightsEngine.CONSISTENCY_WINDOW_DAYS).toString() + " " +
                (WatchUi.loadResource(Rez.Strings.HomeDaysLabel) as String);
            dc.setColor(consistency.isLowConsistency ? Theme.AMBER : Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * ((minDim >= 400) ? 0.775f : 0.785f)).toNumber(), Graphics.FONT_XTINY, consTxt,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Bottom Start Cue
        dc.setColor(Theme.GREEN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * ((minDim >= 400) ? 0.85f : 0.865f)).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.HomeStartCue) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawBaselineBar(
        dc as Graphics.Dc,
        w as Number,
        h as Number,
        minDim as Number,
        status as HrvModels.BaselineStatus
    ) as Void {
        var barW = (w * 0.64f).toNumber();
        var barX = (w - barW) / 2;
        var barH = (minDim * 0.055f).toNumber();
        if (barH < 12) { barH = 12; }
        var barY = (h * 0.60f).toNumber();
        var rad = barH / 2;

        dc.setColor(Theme.SURFACE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(barX, barY, barW, barH, rad);

        // Normal range centered in middle 50% of gauge (0.25..0.75)
        var normX = barX + (barW * 0.25f).toNumber();
        var normW = (barW * 0.50f).toNumber();
        dc.setColor(Theme.BAND_FILL, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(normX, barY + 1, normW, barH - 2, rad - 1);

        // Crisp border around gauge pill
        dc.setPenWidth(1);
        dc.setColor(Theme.BORDER, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(barX, barY, barW, barH, rad);

        // Map 7d baseline relative to SWC normal range
        var span = status.swcHigh - status.swcLow;
        if (span < 0.05f) {
            span = 0.05f;
        }
        var rel = (status.baseline7d - status.swcLow) / span;
        var posFrac = 0.25f + (rel * 0.50f);
        if (posFrac < 0.08f) { posFrac = 0.08f; }
        if (posFrac > 0.92f) { posFrac = 0.92f; }

        var markerX = barX + (barW * posFrac).toNumber();
        var markerY = barY + (barH / 2);
        var dotR = (barH / 2) - 1;
        if (dotR < 4) { dotR = 4; }

        // Layered glowing marker dot
        dc.setColor(Theme.adviceHalo(status.adviceCode), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(markerX, markerY, dotR + 3);
        dc.setColor(Theme.adviceColor(status.adviceCode), Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(markerX, markerY, dotR);
        if (dotR >= 5) {
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(markerX - 1, markerY - 1, 1);
        }

        var daysTxt = (WatchUi.loadResource(Rez.Strings.HomeBaselineLabel) as String) + ": " +
            status.baseline7d.format("%.2f") + " (" + status.daysCollected.toString() + "d)";
        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, barY + barH + (h * 0.048f).toNumber(), Graphics.FONT_XTINY, daysTxt,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
