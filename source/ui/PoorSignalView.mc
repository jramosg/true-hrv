import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class PoorSignalView extends WatchUi.View {
    private var _result as HrvModels.HrvMeasurementResult;

    public function initialize(result as HrvModels.HrvMeasurementResult) {
        View.initialize();
        _result = result;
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

        var qColor = Theme.qualityColor(HrvModels.QUALITY_POOR);
        dc.setColor(qColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.19f).toNumber(), Graphics.FONT_SMALL,
            WatchUi.loadResource(Rez.Strings.PoorSignalTitle) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var artTxt = _result.artifactPct.format("%.1f") + "% " +
            (WatchUi.loadResource(Rez.Strings.PoorSignalArtifacts) as String);
        var beatsLabel = WatchUi.loadResource(Rez.Strings.PoorSignalValidBeats) as String;
        var beatsTxt = (_result.validBeats < 20)
            ? ((WatchUi.loadResource(Rez.Strings.PoorSignalOnly) as String) + " " +
                _result.validBeats.toString() + " " + beatsLabel)
            : (_result.validBeats.toString() + " " + beatsLabel);

        var lowBeatsOnly = (_result.validBeats < 20 && _result.artifactPct <= 10.0f);
        var primaryReason = lowBeatsOnly ? beatsTxt : artTxt;
        var secondaryReason = lowBeatsOnly ? artTxt : beatsTxt;

        Theme.drawPillBadge(
            dc, cx, (h * 0.35f).toNumber(),
            primaryReason, Theme.SURFACE, qColor, Theme.TEXT, Graphics.FONT_XTINY
        );

        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.48f).toNumber(), Graphics.FONT_XTINY, secondaryReason,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.60f).toNumber(), Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.PoorSignalHint1) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx, (h * 0.69f).toNumber(), Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.PoorSignalHint2) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.82f).toNumber(), Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.PoorSignalAction) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
