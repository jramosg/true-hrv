import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

module Theme {
    const BG = 0x000000;
    const SURFACE = 0x161B22;
    const TRACK = 0x262E38;
    const DIVIDER = 0x232C36;
    const BORDER = 0x3A4552;
    const SUBTLE_RING = 0x1B222A;
    const BAND_FILL = 0x11382C;
    const BAND_EDGE = 0x1E5E49;
    const HALO_GREEN = 0x0C4A2E;
    const TEXT = 0xFFFFFF;
    const MUTED = 0x9E9E9E;
    const GREEN = 0x00E676;
    const AMBER = 0xFFB300;
    const RED = 0xFF5252;
    const BLUE = 0x29B6F6;
    const CYAN = 0x00E5FF;

    function enableAA(dc as Graphics.Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
    }

    function adviceColor(code as Number) as Number {
        if (code == HrvModels.ADVICE_GREEN) { return GREEN; }
        if (code == HrvModels.ADVICE_AMBER) { return AMBER; }
        if (code == HrvModels.ADVICE_RED) { return RED; }
        return BLUE;
    }

    function adviceHalo(code as Number) as Number {
        if (code == HrvModels.ADVICE_GREEN) { return 0x0B4F2C; }
        if (code == HrvModels.ADVICE_AMBER) { return 0x4D3600; }
        if (code == HrvModels.ADVICE_RED) { return 0x4D1818; }
        return 0x0C3A52;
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

    function rangePosLabel(pos as Number) as String {
        if (pos > 0) { return WatchUi.loadResource(Rez.Strings.SummaryRangeAbove) as String; }
        if (pos < 0) { return WatchUi.loadResource(Rez.Strings.SummaryRangeBelow) as String; }
        return WatchUi.loadResource(Rez.Strings.SummaryRangeWithin) as String;
    }

    function rangePosColor(pos as Number) as Number {
        if (pos > 0) { return CYAN; }
        if (pos < 0) { return AMBER; }
        return MUTED;
    }

    function insightTagLabel(mask as Number) as String {
        if (mask == HrvModels.TAG_ALCOHOL) { return WatchUi.loadResource(Rez.Strings.TagAlcohol) as String; }
        if (mask == HrvModels.TAG_TRAVEL) { return WatchUi.loadResource(Rez.Strings.TagTravel) as String; }
        if (mask == HrvModels.TAG_HARD_TRAIN) { return WatchUi.loadResource(Rez.Strings.InsightsTagHard) as String; }
        if (mask == HrvModels.TAG_LATE_MEAL) { return WatchUi.loadResource(Rez.Strings.TagLateMeal) as String; }
        if (mask == HrvModels.TAG_CAFFEINE) { return WatchUi.loadResource(Rez.Strings.InsightsTagCaff) as String; }
        if (mask == HrvModels.TAG_CYCLE) { return WatchUi.loadResource(Rez.Strings.InsightsTagCycle) as String; }
        return "";
    }

    function effectColor(effectPct as Float) as Number {
        if (effectPct >= 3.0f) { return GREEN; }
        if (effectPct <= -3.0f) { return AMBER; }
        return TEXT;
    }

    function drawSubtleBorder(dc as Graphics.Dc, cx as Number, cy as Number, minDim as Number) as Void {
        dc.setPenWidth(2);
        dc.setColor(SUBTLE_RING, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, (minDim / 2) - 4);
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

        // Rounded circular end-caps at 90 deg and endDeg
        var capR = penWidth / 2;
        if (capR >= 2) {
            dc.fillCircle(cx, cy - radius, capR);
            var rad = (endDeg.toFloat() * 3.14159265f) / 180.0f;
            var ex = cx + Math.round(radius.toFloat() * Math.cos(rad)).toNumber();
            var ey = cy - Math.round(radius.toFloat() * Math.sin(rad)).toNumber();
            dc.fillCircle(ex, ey, capR);
        }
    }

    function drawHeroMetric(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        numStr as String,
        unitStr as String,
        numColor as Number,
        unitColor as Number,
        minDim as Number
    ) as Void {
        var numFont = (minDim >= 360) ? Graphics.FONT_NUMBER_HOT : Graphics.FONT_NUMBER_MEDIUM;
        var unitFont = (minDim >= 360) ? Graphics.FONT_SMALL : Graphics.FONT_XTINY;

        var numW = dc.getTextWidthInPixels(numStr, numFont);
        var unitW = (unitStr.length() > 0) ? dc.getTextWidthInPixels(unitStr, unitFont) : 0;
        var totalW = numW + unitW;
        var startX = cx - (totalW / 2);

        dc.setColor(numColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(startX, cy, numFont, numStr, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        if (unitW > 0) {
            var numH = dc.getFontHeight(numFont);
            var unitY = cy + (numH / 6);
            dc.setColor(unitColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(startX + numW, unitY, unitFont, unitStr, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function drawDivider(dc as Graphics.Dc, leftX as Number, rightX as Number, y as Number) as Void {
        dc.setPenWidth(1);
        dc.setColor(DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(leftX, y, rightX, y);
    }

    // `text` if it fits the round screen at row `y`, else `alt`. The width
    // is the chord of the circle at that row, minus a margin for the bezel.
    function fitText(
        dc as Graphics.Dc,
        text as String,
        alt as String,
        font as Graphics.FontType,
        y as Number
    ) as String {
        var r = dc.getWidth() / 2;
        var dy = y - (dc.getHeight() / 2);
        var chord = 2 * Math.sqrt((r * r) - (dy * dy)).toNumber();
        var maxW = chord - (dc.getWidth() * 0.06f).toNumber();
        return (dc.getTextWidthInPixels(text, font) <= maxW) ? text : alt;
    }

    function drawPillBadge(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        text as String,
        bgColor as Number,
        borderColor as Number,
        textColor as Number,
        font as Graphics.FontType
    ) as Void {
        var tw = dc.getTextWidthInPixels(text, font);
        var th = dc.getFontHeight(font);
        var padX = 14;
        var padY = 4;
        var pillW = tw + (padX * 2);
        var pillH = th + (padY * 2);
        var px = cx - (pillW / 2);
        var py = cy - (pillH / 2);
        var rad = pillH / 2;

        dc.setColor(bgColor, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(px, py, pillW, pillH, rad);
        dc.setPenWidth(1);
        dc.setColor(borderColor, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(px, py, pillW, pillH, rad);

        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, font, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawEcgPulse(
        dc as Graphics.Dc,
        cx as Number,
        cy as Number,
        width as Number,
        height as Number,
        color as Number
    ) as Void {
        var x0 = cx - (width / 2);
        var w = width.toFloat();
        var h = height.toFloat();
        var pts = [
            [0.00f, 0.00f],
            [0.24f, 0.00f],
            [0.31f, -0.22f],
            [0.37f, 0.00f],
            [0.43f, 0.24f],
            [0.49f, -1.00f],
            [0.56f, 0.55f],
            [0.62f, 0.00f],
            [0.72f, -0.28f],
            [0.80f, 0.00f],
            [1.00f, 0.00f]
        ] as Array<Array<Float> >;

        dc.setPenWidth(2);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < pts.size() - 1; i++) {
            var px1 = x0 + Math.round(pts[i][0] * w).toNumber();
            var py1 = cy + Math.round(pts[i][1] * h).toNumber();
            var px2 = x0 + Math.round(pts[i + 1][0] * w).toNumber();
            var py2 = cy + Math.round(pts[i + 1][1] * h).toNumber();
            dc.drawLine(px1, py1, px2, py2);
        }
    }

    function formatDeleteConfirm(rec as HrvModels.DailyRecord) as String {
        var tmpl = WatchUi.loadResource(Rez.Strings.DeleteConfirmOne) as String;
        return Lang.format(tmpl, [HistoryStore.formatShortDate(rec.date), rec.rmssd.format("%.0f")]);
    }

    function formatDeleteAllConfirm(count as Number) as String {
        var tmpl = WatchUi.loadResource(Rez.Strings.DeleteConfirmAll) as String;
        return Lang.format(tmpl, [count.toString()]);
    }
}
