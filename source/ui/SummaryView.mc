import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

class SummaryView extends WatchUi.View {
    private var _result as HrvModels.HrvMeasurementResult;
    private var _record as HrvModels.DailyRecord;
    private var _status as HrvModels.BaselineStatus;
    private var _fitSaved as Boolean;
    private var _sync as IntervalsSync;

    private var _page as Number = 0;
    private var _totalPages as Number = 3;
    private var _syncState as Number = 0; // 0=off, 1=pending, 2=ok, 3=fail
    private var _syncStarted as Boolean = false;
    private var _deleted as Boolean = false;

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
        _totalPages = result.isOrthostatic ? 4 : 3;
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
        if (_deleted) {
            return;
        }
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

    public function getRecord() as HrvModels.DailyRecord {
        return _record;
    }

    public function isDeleted() as Boolean {
        return _deleted;
    }

    public function hasExternalCopy() as Boolean {
        return _fitSaved || _syncState == 1 || _syncState == 2;
    }

    public function markDeleted() as Void {
        _deleted = true;
        WatchUi.requestUpdate();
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

        if (_deleted) {
            Theme.drawSubtleBorder(dc, cx, cy, minDim);
            dc.setColor(Theme.AMBER, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.30f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.ReadingDeleted) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.46f).toNumber(), Graphics.FONT_XTINY, _record.date + " • " + _record.rmssd.format("%.0f") + " ms",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            if (hasExternalCopy()) {
                dc.drawText(cx, (h * 0.58f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.DeleteLocalOnly) as String,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            dc.drawText(cx, (h * 0.76f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.PressBackContinue) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (_page == 0) {
            drawMainPage(dc, cx, cy, h, minDim);
        } else if (_page == 1) {
            drawDetailsPage(dc, w, h, cx, cy, minDim);
        } else if (_page == 2) {
            drawContextPage(dc, w, h, cx, cy, minDim);
        } else {
            drawOrthoPage(dc, w, h, cx, cy, minDim);
        }

        drawPageDots(dc, cx, h, minDim);
    }

    private function drawMainPage(dc as Graphics.Dc, cx as Number, cy as Number, h as Number, minDim as Number) as Void {
        var advColor = Theme.adviceColor(_status.adviceCode);
        var penW = (minDim * 0.032f).toNumber();
        if (penW < 6) { penW = 6; }
        Theme.drawProgressRing(dc, cx, cy, (minDim / 2) - penW, penW, _result.score / 10.0f, advColor);

        var calibrated = (_status.daysCollected >= 4);

        // The 454 px AMOLED watches have no room for the title inside the ring.
        if (minDim < 400) {
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * (calibrated ? 0.14f : 0.15f)).toNumber(), Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.SummaryTitle) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        dc.setColor(advColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * (calibrated ? 0.23f : 0.25f)).toNumber(), Graphics.FONT_SMALL,
            Theme.adviceTitle(_status.adviceCode),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (calibrated) {
            dc.setColor(Theme.rangePosColor(_status.rangePos), Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.315f).toNumber(), Graphics.FONT_XTINY,
                Theme.rangePosLabel(_status.rangePos),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        Theme.drawHeroMetric(
            dc, cx, (h * (calibrated ? 0.45f : 0.40f)).toNumber(),
            _result.rmssd.format("%.0f"), " ms",
            Theme.TEXT, Theme.TEXT, minDim
        );

        var scoreRhr = _result.score.format("%.1f") + "/10  •  " + _result.rhr.format("%.0f") + " bpm";
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * (calibrated ? 0.58f : 0.54f)).toNumber(), Graphics.FONT_XTINY, scoreRhr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var qTxt = (WatchUi.loadResource(Rez.Strings.SummaryQuality) as String) + ": " +
            Theme.qualityLabel(_result.quality) + " (" + _result.artifactPct.format("%.1f") + "%)";
        Theme.drawPillBadge(
            dc, cx, (h * (calibrated ? 0.69f : 0.66f)).toNumber(),
            qTxt, Theme.SURFACE, Theme.qualityColor(_result.quality),
            Theme.qualityColor(_result.quality), Graphics.FONT_XTINY
        );

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * (calibrated ? 0.80f : 0.78f)).toNumber(), Graphics.FONT_XTINY,
            Theme.adviceDesc(_status.adviceCode),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawDetailsPage(dc as Graphics.Dc, w as Number, h as Number, cx as Number, cy as Number, minDim as Number) as Void {
        Theme.drawSubtleBorder(dc, cx, cy, minDim);

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.14f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.SummaryDetailsTitle) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var leftX = (w * 0.14f).toNumber();
        var rightX = (w * 0.86f).toNumber();
        var y = (h * 0.25f).toNumber();
        var step = (h * 0.092f).toNumber();

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryLnRmssd) as String, _result.lnRmssd.format("%.2f"));
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryBaseline7d) as String, _status.baseline7d.format("%.2f"));
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryNormal60d) as String, _status.swcLow.format("%.2f") + "-" + _status.swcHigh.format("%.2f"));
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummarySdnn) as String, _result.sdnn.format("%.1f") + " ms");
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryPnn50) as String, _result.pnn50.format("%.1f") + "%");

        if (_record.tags != 0) {
            Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
            y += step;
            var tStr = HrvModels.formatTagsShort(_record.tags);
            if (tStr.length() > 14) {
                var sub = tStr.substring(0, 14);
                if (sub != null) { tStr = sub; }
            }
            drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryTags) as String, tStr);
        }

        var fitTxt = _fitSaved
            ? (WatchUi.loadResource(Rez.Strings.SummaryFitSaved) as String)
            : (WatchUi.loadResource(Rez.Strings.SummaryFitOff) as String);
        var syncTxt = WatchUi.loadResource(Rez.Strings.SummaryNotSynced) as String;
        if (_syncState == 1) { syncTxt = WatchUi.loadResource(Rez.Strings.SummarySyncPending) as String; }
        else if (_syncState == 2) { syncTxt = WatchUi.loadResource(Rez.Strings.SummarySynced) as String; }
        else if (_syncState == 3) { syncTxt = WatchUi.loadResource(Rez.Strings.MenuSyncFail) as String; }

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        if (minDim >= 400) {
            // Two lines: the 454 px AMOLED watches cannot fit both on one chord.
            dc.drawText(cx, (h * 0.77f).toNumber(), Graphics.FONT_XTINY, fitTxt,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(cx, (h * 0.84f).toNumber(), Graphics.FONT_XTINY, syncTxt,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.drawText(cx, (h * 0.80f).toNumber(), Graphics.FONT_XTINY, fitTxt + " • " + syncTxt,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    private function drawContextPage(dc as Graphics.Dc, w as Number, h as Number, cx as Number, cy as Number, minDim as Number) as Void {
        Theme.drawSubtleBorder(dc, cx, cy, minDim);

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.15f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.SummaryContextTitle) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var leftX = (w * 0.14f).toNumber();
        var rightX = (w * 0.86f).toNumber();
        var y = (h * 0.28f).toNumber();
        var step = (h * 0.112f).toNumber();

        var cvTxt = _status.cv7Valid
            ? (_status.cv7.format("%.1f") + "%")
            : (WatchUi.loadResource(Rez.Strings.SummaryCvNa) as String);
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryCv7) as String, cvTxt);
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        var ratioTxt = (_result.meanRr > 0.0f)
            ? (((_result.rmssd / _result.meanRr) * 100.0f).format("%.1f") + "%")
            : "--";
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryRmssdRr) as String, ratioTxt);
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryRhr7d) as String,
            _status.rhr7d.format("%.1f") + " bpm");
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        var rhr60Txt = (_status.daysCollected >= 2)
            ? (_status.rhrMean60d.format("%.1f") + "+/-" + _status.rhrSd60d.format("%.1f"))
            : (_status.rhrMean60d.format("%.1f") + " bpm");
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryRhr60d) as String, rhr60Txt);
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryBaselineDays) as String,
            _status.daysCollected.toString());
    }

    private function drawOrthoPage(dc as Graphics.Dc, w as Number, h as Number, cx as Number, cy as Number, minDim as Number) as Void {
        Theme.drawSubtleBorder(dc, cx, cy, minDim);

        var hasOrthoRef = (_status.orthoCount60d >= BaselineEngine.MIN_ORTHO_REF_SAMPLES);

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * (hasOrthoRef ? 0.14f : 0.15f)).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.SummaryOrthoTitle) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var wide = (minDim >= 400);
        var leftX = (w * (wide ? 0.10f : 0.14f)).toNumber();
        var rightX = (w * (wide ? 0.90f : 0.86f)).toNumber();
        var y = (h * (hasOrthoRef ? 0.25f : 0.28f)).toNumber();
        var step = (h * (hasOrthoRef ? 0.096f : 0.112f)).toNumber();

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummarySupine) as String,
            _result.rmssd.format("%.0f") + "ms / " + _result.rhr.format("%.0f") + "bpm");
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryStanding) as String,
            _result.standRmssd.format("%.0f") + "ms / " + _result.standHr.format("%.0f") + "bpm");
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryPeakHr) as String,
            _result.peakStandHr.toString() + " bpm");
        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        var sign = (_result.orthoDeltaHr >= 0.0f) ? "+" : "";
        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryDeltaHr) as String,
            sign + _result.orthoDeltaHr.format("%.0f") + " bpm");

        if (hasOrthoRef) {
            var dDiff = Math.round(_result.orthoDeltaHr - _status.orthoDhrMean60d).toNumber();
            var dSign = (dDiff > 0) ? "+" : "";
            var cmpTxt = dSign + dDiff.toString() + " " + (WatchUi.loadResource(Rez.Strings.SummaryOrthoVsAvg) as String);
            y += (step * 0.85f).toNumber();
            dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
            dc.drawText(rightX, y, Graphics.FONT_XTINY, cmpTxt, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        Theme.drawDivider(dc, leftX, rightX, y + (step / 2));
        y += step;

        drawRow(dc, leftX, rightX, y, WatchUi.loadResource(Rez.Strings.SummaryOrthoRatio) as String,
            _result.orthoRmssdRatio.format("%.2f") + "x");
    }

    private function drawRow(dc as Graphics.Dc, lx as Number, rx as Number, y as Number, label as String, val as String) as Void {
        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(lx, y, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(rx, y, Graphics.FONT_XTINY, val, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawPageDots(dc as Graphics.Dc, cx as Number, h as Number, minDim as Number) as Void {
        var dotR = minDim / 70;
        if (dotR < 3) { dotR = 3; }
        var spacing = dotR * 4;
        var startX = cx - (((_totalPages - 1) * spacing) / 2);
        var y = (h * 0.90f).toNumber();
        for (var i = 0; i < _totalPages; i++) {
            dc.setColor((i == _page) ? Theme.TEXT : Theme.BORDER, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(startX + i * spacing, y, dotR);
        }
    }
}
