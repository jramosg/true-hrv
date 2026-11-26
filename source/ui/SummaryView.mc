import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class SummaryView extends WatchUi.View {
    private var _result as HrvModels.HrvMeasurementResult;
    private var _record as HrvModels.DailyRecord;
    private var _status as HrvModels.BaselineStatus;
    private var _fitSaved as Boolean;
    private var _sync as IntervalsSync;

    private var _page as Number = 0;
    private var _totalPages as Number = 2;
    private var _syncState as Number = 0; // 0=off, 1=pending, 2=ok, 3=fail
    private var _syncStarted as Boolean = false;

    public function initialize(
        result as HrvModels.HrvMeasurementResult,
        record as HrvModels.DailyRecord,
        status as HrvModels.BaselineStatus,
        fitSaved as Boolean
    ) {
        View.initialize();
        _result = result;
        _record = record;
        _status = status;
        _fitSaved = fitSaved;
        _totalPages = result.isOrthostatic ? 3 : 2;
        _sync = new IntervalsSync();
    }

    public function onShow() as Void {
        if (!_syncStarted) {
            _syncStarted = true;
            if (AppConfig.isIntervalsEnabled() && AppConfig.getIntervalsApiKey().length() > 0) {
                _syncState = 1;
                if (!_sync.syncRecord(_record, method(:onSyncResult))) {
                    _syncState = 3;
                }
            }
        }
    }

    public function onSyncResult(ok as Boolean) as Void {
        _syncState = ok ? 2 : 3;
        _record.synced = ok;
        WatchUi.requestUpdate();
    }

    public function nextPage() as Void {
        _page = (_page + 1) % _totalPages;
        WatchUi.requestUpdate();
    }

    public function prevPage() as Void {
        _page = (_page - 1 + _totalPages) % _totalPages;
        WatchUi.requestUpdate();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var minDim = (w < h) ? w : h;

        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();

        if (_page == 0) {
            drawMainPage(dc, cx, cy, h, minDim);
        } else if (_page == 1) {
            drawDetailsPage(dc, w, h, cx);
        } else {
            drawOrthoPage(dc, w, h, cx);
        }

        drawPageDots(dc, cx, h);
    }

    private function drawMainPage(dc as Graphics.Dc, cx as Number, cy as Number, h as Number, minDim as Number) as Void {
        var advColor = Theme.adviceColor(_status.adviceCode);
        Theme.drawProgressRing(dc, cx, cy, (minDim / 2) - 4, 6, _result.score / 10.0f, advColor);

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.11f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.SummaryTitle) as String, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(advColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.21f).toNumber(), Graphics.FONT_SMALL, Theme.adviceTitle(_status.adviceCode), Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.34f).toNumber(), Graphics.FONT_NUMBER_MILD, _result.rmssd.format("%.0f") + " ms", Graphics.TEXT_JUSTIFY_CENTER);

        var scoreRhr = _result.score.format("%.1f") + "/10  •  " + _result.rhr.format("%.0f") + " bpm";
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.54f).toNumber(), Graphics.FONT_XTINY, scoreRhr, Graphics.TEXT_JUSTIFY_CENTER);

        var qTxt = (WatchUi.loadResource(Rez.Strings.SummaryQuality) as String) + ": " +
            Theme.qualityLabel(_result.quality) + " (" + _result.artifactPct.format("%.1f") + "%)";
        dc.setColor(Theme.qualityColor(_result.quality), Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.64f).toNumber(), Graphics.FONT_XTINY, qTxt, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.74f).toNumber(), Graphics.FONT_XTINY, Theme.adviceDesc(_status.adviceCode), Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawDetailsPage(dc as Graphics.Dc, w as Number, h as Number, cx as Number) as Void {
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.10f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.SummaryDetailsTitle) as String, Graphics.TEXT_JUSTIFY_CENTER);

        var leftX = (w * 0.16f).toNumber();
        var rightX = (w * 0.84f).toNumber();
        var y = (h * 0.21f).toNumber();
        var step = (h * 0.085f).toNumber();

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryLnRmssd) as String, _result.lnRmssd.format("%.2f"));
        y += step;
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryBaseline7d) as String, _status.baseline7d.format("%.2f"));
        y += step;
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryNormal60d) as String, _status.swcLow.format("%.2f") + "-" + _status.swcHigh.format("%.2f"));
        y += step;
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummarySdnn) as String, _result.sdnn.format("%.1f") + " ms");
        y += step;
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryPnn50) as String, _result.pnn50.format("%.1f") + "%");
        y += step;

        if (_record.tags != 0) {
            var tStr = HrvModels.formatTagsShort(_record.tags);
            if (tStr.length() > 14) {
                var sub = tStr.substring(0, 14);
                if (sub != null) { tStr = sub; }
            }
            drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryTags) as String, tStr);
            y += step;
        }

        var fitTxt = _fitSaved
            ? (WatchUi.loadResource(Rez.Strings.SummaryFitSaved) as String)
            : (WatchUi.loadResource(Rez.Strings.SummaryFitOff) as String);
        var syncTxt = WatchUi.loadResource(Rez.Strings.SummaryNotSynced) as String;
        if (_syncState == 1) { syncTxt = WatchUi.loadResource(Rez.Strings.SummarySyncPending) as String; }
        else if (_syncState == 2) { syncTxt = WatchUi.loadResource(Rez.Strings.SummarySynced) as String; }
        else if (_syncState == 3) { syncTxt = WatchUi.loadResource(Rez.Strings.MenuSyncFail) as String; }

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.78f).toNumber(), Graphics.FONT_XTINY, fitTxt + "  •  " + syncTxt, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawOrthoPage(dc as Graphics.Dc, w as Number, h as Number, cx as Number) as Void {
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.11f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.SummaryOrthoTitle) as String, Graphics.TEXT_JUSTIFY_CENTER);

        var leftX = (w * 0.16f).toNumber();
        var rightX = (w * 0.84f).toNumber();
        var y = (h * 0.25f).toNumber();
        var step = (h * 0.10f).toNumber();

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummarySupine) as String,
            _result.rmssd.format("%.0f") + "ms / " + _result.rhr.format("%.0f") + "bpm");
        y += step;
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryStanding) as String,
            _result.standRmssd.format("%.0f") + "ms / " + _result.standHr.format("%.0f") + "bpm");
        y += step;
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryPeakHr) as String,
            _result.peakStandHr.toString() + " bpm");
        y += step;
        var sign = (_result.orthoDeltaHr >= 0.0f) ? "+" : "";
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryDeltaHr) as String,
            sign + _result.orthoDeltaHr.format("%.0f") + " bpm");
        y += step;
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryOrthoRatio) as String,
            _result.orthoRmssdRatio.format("%.2f") + "x");
    }

    private function drawRow(dc as Graphics.Dc, lx as Number, rx as Number, y as Number, label as String, val as String) as Void {
        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(lx, y, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(rx, y, Graphics.FONT_XTINY, val, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    private function drawPageDots(dc as Graphics.Dc, cx as Number, h as Number) as Void {
        var spacing = 12;
        var startX = cx - (((_totalPages - 1) * spacing) / 2);
        var y = (h * 0.90f).toNumber();
        for (var i = 0; i < _totalPages; i++) {
            dc.setColor((i == _page) ? Theme.TEXT : Theme.TRACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(startX + i * spacing, y, 3);
        }
    }
}
