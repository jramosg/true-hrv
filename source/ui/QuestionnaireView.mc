import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class QuestionnaireView extends WatchUi.View {
    private var _result as HrvModels.HrvMeasurementResult;
    private var _step as Number = 0;
    private var _values as Array<Number> = [3, 2, 2, 2, 3] as Array<Number>;

    public function initialize(result as HrvModels.HrvMeasurementResult) {
        View.initialize();
        _result = result;
    }

    public function setStepAndValue(step as Number, values as Array<Number>) as Void {
        _step = step;
        _values = values;
        WatchUi.requestUpdate();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();

        var header = (WatchUi.loadResource(Rez.Strings.QuestTitle) as String) + " (" + (_step + 1).toString() + "/5) • " + _result.rmssd.format("%.0f") + "ms";
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.11f).toNumber(), Graphics.FONT_XTINY, header, Graphics.TEXT_JUSTIFY_CENTER);

        var qLabel = getQuestionLabel(_step);
        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.23f).toNumber(), Graphics.FONT_SMALL, qLabel, Graphics.TEXT_JUSTIFY_CENTER);

        var val = _values[_step];
        var valColor = getBarColor(_step, val);

        // 5-segment horizontal picker bar
        var segCount = 5;
        var gap = 5;
        var totalW = (w * 0.70f).toNumber();
        var segW = (totalW - (gap * (segCount - 1))) / segCount;
        var startX = (w - (segW * segCount + gap * (segCount - 1))) / 2;
        var barY = (h * 0.42f).toNumber();
        var barH = 22;

        for (var i = 0; i < segCount; i++) {
            var x = startX + i * (segW + gap);
            var active = ((i + 1) <= val);
            dc.setColor(active ? valColor : Theme.TRACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x, barY, segW, barH, 4);
        }

        // Numeric + descriptive label
        var desc = val.toString() + "/5  •  " + getScaleLabel(_step, val);
        dc.setColor(valColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.58f).toNumber(), Graphics.FONT_XTINY, desc, Graphics.TEXT_JUSTIFY_CENTER);

        // Footer hints
        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.74f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.QuestHint) as String, Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(cx, (h * 0.84f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.QuestSkip) as String, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function getQuestionLabel(step as Number) as String {
        if (step == 0) { return WatchUi.loadResource(Rez.Strings.QuestSleep) as String; }
        if (step == 1) { return WatchUi.loadResource(Rez.Strings.QuestFatigue) as String; }
        if (step == 2) { return WatchUi.loadResource(Rez.Strings.QuestSoreness) as String; }
        if (step == 3) { return WatchUi.loadResource(Rez.Strings.QuestStress) as String; }
        return WatchUi.loadResource(Rez.Strings.QuestCondition) as String;
    }

    private function getScaleLabel(step as Number, val as Number) as String {
        if (step == 0 || step == 4) {
            if (val == 1) { return WatchUi.loadResource(Rez.Strings.SleepVeryPoor) as String; }
            if (val == 2) { return WatchUi.loadResource(Rez.Strings.SleepPoor) as String; }
            if (val == 3) { return WatchUi.loadResource(Rez.Strings.SleepOk) as String; }
            if (val == 4) { return WatchUi.loadResource(Rez.Strings.SleepGood) as String; }
            return WatchUi.loadResource(Rez.Strings.SleepGreat) as String;
        }
        if (val == 1) { return WatchUi.loadResource(Rez.Strings.ScaleVeryLow) as String; }
        if (val == 2) { return WatchUi.loadResource(Rez.Strings.ScaleLow) as String; }
        if (val == 3) { return WatchUi.loadResource(Rez.Strings.ScaleModerate) as String; }
        if (val == 4) { return WatchUi.loadResource(Rez.Strings.ScaleHigh) as String; }
        return WatchUi.loadResource(Rez.Strings.ScaleVeryHigh) as String;
    }

    private function getBarColor(step as Number, val as Number) as Number {
        // Sleep & Physical Readiness: higher is better
        if (step == 0 || step == 4) {
            if (val >= 4) { return Theme.GREEN; }
            if (val == 3) { return Theme.BLUE; }
            if (val == 2) { return Theme.AMBER; }
            return Theme.RED;
        }
        // Fatigue, Soreness, Stress: lower is better
        if (val <= 2) { return Theme.GREEN; }
        if (val == 3) { return Theme.AMBER; }
        return Theme.RED;
    }
}
