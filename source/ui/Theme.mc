import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

module Theme {
    const BG = 0x000000;
    const SURFACE = 0x161B22;
    const TRACK = 0x2A323D;
    const TEXT = 0xFFFFFF;
    const MUTED = 0x9E9E9E;
    const GREEN = 0x00E676;
    const AMBER = 0xFFB300;
    const RED = 0xFF5252;
    const BLUE = 0x29B6F6;
    const CYAN = 0x00E5FF;

    function adviceColor(code as Number) as Number {
        if (code == HrvModels.ADVICE_GREEN) { return GREEN; }
        if (code == HrvModels.ADVICE_AMBER) { return AMBER; }
        if (code == HrvModels.ADVICE_RED) { return RED; }
        return BLUE;
    }

    function adviceTitle(code as Number) as String {
        if (code == HrvModels.ADVICE_GREEN) { return WatchUi.loadResource(Rez.Strings.AdviceGreenTitle) as String; }
        if (code == HrvModels.ADVICE_AMBER) { return WatchUi.loadResource(Rez.Strings.AdviceAmberTitle) as String; }
        if (code == HrvModels.ADVICE_RED) { return WatchUi.loadResource(Rez.Strings.AdviceRedTitle) as String; }
        return WatchUi.loadResource(Rez.Strings.AdviceBuildingTitle) as String;
    }

    function adviceDesc(code as Number) as String {
        if (code == HrvModels.ADVICE_GREEN) { return WatchUi.loadResource(Rez.Strings.AdviceGreenDesc) as String; }
        if (code == HrvModels.ADVICE_AMBER) { return WatchUi.loadResource(Rez.Strings.AdviceAmberDesc) as String; }
        if (code == HrvModels.ADVICE_RED) { return WatchUi.loadResource(Rez.Strings.AdviceRedDesc) as String; }
        return WatchUi.loadResource(Rez.Strings.AdviceBuildingDesc) as String;
    }

    function qualityLabel(q as Number) as String {
        if (q == HrvModels.QUALITY_GOOD) { return WatchUi.loadResource(Rez.Strings.QualityGood) as String; }
        if (q == HrvModels.QUALITY_FAIR) { return WatchUi.loadResource(Rez.Strings.QualityFair) as String; }
        return WatchUi.loadResource(Rez.Strings.QualityPoor) as String;
    }

    function qualityColor(q as Number) as Number {
        if (q == HrvModels.QUALITY_GOOD) { return GREEN; }
        if (q == HrvModels.QUALITY_FAIR) { return AMBER; }
        return RED;
    }

    function drawProgressRing(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        radius as Number,
        penWidth as Number,
        progress as Float,
        color as Number
    ) as Void {
        dc.setPenWidth(penWidth);
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, radius);

        if (progress <= 0.0f) {
            return;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (progress >= 0.995f) {
            dc.drawCircle(cx, cy, radius);
            return;
        }
        var sweep = (progress * 360.0f).toNumber();
        if (sweep <= 0) {
            return;
        }
        var endDeg = (90 - sweep + 360) % 360;
        dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, 90, endDeg);
    }
}
