import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

class InsightsView extends WatchUi.View {
    private const VISIBLE_ROWS = 4;
    private var _insights as Array<InsightsEngine.TagInsight>;
    private var _offset as Number = 0;

    public function initialize() {
        View.initialize();
        _insights = InsightsEngine.computeTagInsights(HistoryStore.loadAll());
    }

    public function scrollDown() as Boolean {
        if (_offset + VISIBLE_ROWS < _insights.size()) {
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
        dc.drawText(cx, (h * 0.145f).toNumber(), Graphics.FONT_SMALL,
            WatchUi.loadResource(Rez.Strings.InsightsTitle) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var count = _insights.size();
        if (count == 0) {
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.42f).toNumber(), Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.InsightsEmpty1) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(cx, (h * 0.52f).toNumber(), Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.InsightsEmpty2) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.67f).toNumber(), Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.InsightsEmptyHint) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.235f).toNumber(), Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.InsightsSubtitle) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Wider rows on the 454 px AMOLED watches so a tag label never meets its value.
        var wide = (minDim >= 400);
        var leftX = (w * (wide ? 0.10f : 0.13f)).toNumber();
        var rightX = (w * (wide ? 0.90f : 0.87f)).toNumber();
        var y = (h * 0.35f).toNumber();
        var rowStep = (h * 0.125f).toNumber();
        var hasLowSample = false;

        for (var i = 0; i < VISIBLE_ROWS; i++) {
            var idx = _offset + i;
            if (idx >= count) {
                break;
            }
            var item = _insights[idx];
            if (item.lowSample) {
                hasLowSample = true;
            }

            var tagLabel = Theme.insightTagLabel(item.tagMask);
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(leftX, y, Graphics.FONT_XTINY, tagLabel,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

            var pctInt = Math.round(item.effectPct).toNumber();
            var pctStr = (pctInt > 0) ? ("+" + pctInt.toString() + "%") : (pctInt.toString() + "%");
            var sampleStr = " (n=" + item.nTagged.toString() + ")" + (item.lowSample ? "*" : "");
            var rightTxt = pctStr + sampleStr;

            dc.setColor(Theme.effectColor(item.effectPct), Graphics.COLOR_TRANSPARENT);
            dc.drawText(rightX, y, Graphics.FONT_XTINY, rightTxt,
                Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);

            if (i < VISIBLE_ROWS - 1 && (idx + 1) < count) {
                Theme.drawDivider(dc, leftX, rightX, y + (rowStep / 2));
            }
            y += rowStep;
        }

        if (hasLowSample) {
            dc.setColor(Theme.AMBER, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.855f).toNumber(), Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.InsightsLowSample) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.855f).toNumber(), Graphics.FONT_XTINY,
                WatchUi.loadResource(Rez.Strings.InsightsAssocNote) as String,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }
}
