import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class ProbeView extends WatchUi.View {
    private var _probe as PmdProbeBle;
    private var _timer as Timer.Timer? = null;

    public function initialize(probe as PmdProbeBle) {
        View.initialize();
        _probe = probe;
    }

    public function onShow() as Void {
        if (_timer == null) {
            var t = new Timer.Timer();
            _timer = t;
            t.start(method(:onTick), 1000, true);
        }
    }

    public function onHide() as Void {
        var t = _timer;
        if (t != null) {
            t.stop();
            _timer = null;
        }
    }

    public function onTick() as Void {
        WatchUi.requestUpdate();
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var nowMs = System.getTimer();
        var elapsedSec = (nowMs - _probe.runStartMs) / 1000;
        if (elapsedSec < 0) {
            elapsedSec = 0;
        }
        var mm = elapsedSec / 60;
        var ss = elapsedSec % 60;
        var timeStr = mm.format("%02d") + ":" + ss.format("%02d");

        var headerText = _probe.stateText + " " + timeStr;
        var headerColor = Graphics.COLOR_YELLOW;
        if (_probe.step >= _probe.STEP_READ_CP && _probe.step <= _probe.STEP_START_ECG &&
            (nowMs - _probe.stepStartMs) > 5000) {
            headerText = "STALL@" + _probe.step + " " + timeStr;
            headerColor = Graphics.COLOR_RED;
        } else if (_probe.step == _probe.STEP_STREAMING && _probe.ecgPkts > 0) {
            headerColor = Graphics.COLOR_GREEN;
        } else if (_probe.stateText.find("ERR") != null ||
                   _probe.stateText.find("NO ") != null ||
                   _probe.stateText.find("FAIL") != null) {
            headerColor = Graphics.COLOR_RED;
        }

        dc.setColor(headerColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 6) / 100, Graphics.FONT_TINY, headerText, Graphics.TEXT_JUSTIFY_CENTER);

        var devLine = _probe.deviceName;
        if (_probe.stateText.equals("SCAN")) {
            devLine = "Seen HR: " + _probe.seenHrCount;
            if (_probe.lastSeenName.length() > 0) {
                devLine += " " + _probe.lastSeenName;
            }
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 16) / 100, Graphics.FONT_XTINY, devLine, Graphics.TEXT_JUSTIFY_CENTER);

        // Key verdict line: packet size in bytes
        var szLine = "SZ: " + _probe.lastPktSize + "B (" + _probe.minPktSize + ".." + _probe.maxPktSize + ")";
        var szColor = Graphics.COLOR_LT_GRAY;
        if (_probe.maxPktSize > 20) {
            szColor = Graphics.COLOR_GREEN;
        } else if (_probe.maxPktSize > 0) {
            szColor = Graphics.COLOR_YELLOW;
        }
        dc.setColor(szColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 26) / 100, Graphics.FONT_TINY, szLine, Graphics.TEXT_JUSTIFY_CENTER);

        // Packet rate & effective sample rate
        var rateStr = "0.0";
        var hzStr = "0";
        if (_probe.streamStartMs > 0 && _probe.ecgPkts > 0) {
            var streamMs = nowMs - _probe.streamStartMs;
            if (streamMs >= 500) {
                var rate = (_probe.ecgPkts.toFloat() * 1000.0f) / streamMs.toFloat();
                var hz = (_probe.totalSamples.toFloat() * 1000.0f) / streamMs.toFloat();
                rateStr = rate.format("%.1f");
                hzStr = hz.format("%.0f");
            }
        }
        var pktLine = "PKT:" + _probe.ecgPkts + " (" + rateStr + "/s) " + hzStr + "Hz";
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 37) / 100, Graphics.FONT_XTINY, pktLine, Graphics.TEXT_JUSTIFY_CENTER);

        // Control point response or handshake statuses
        var gattLine = "";
        if (_probe.lastErr.length() > 0) {
            gattLine = "ERR: " + _probe.lastErr;
        } else if (_probe.cpRespHex.length() > 0) {
            gattLine = "CP:" + _probe.cpRespHex;
        } else {
            gattLine = "R:" + fmtSt(_probe.cpReadStatus) +
                       " I:" + fmtSt(_probe.cpIndStatus) +
                       " D:" + fmtSt(_probe.dataNotifStatus) +
                       " W:" + fmtSt(_probe.startWrStatus);
        }
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 47) / 100, Graphics.FONT_XTINY, gattLine, Graphics.TEXT_JUSTIFY_CENTER);

        // HRS + RR + Free heap
        var freeKb = System.getSystemStats().freeMemory / 1024;
        var hrLine = "HR:" + _probe.hrBpm + " RR:" + _probe.rrCount + " " + freeKb + "K";
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 57) / 100, Graphics.FONT_XTINY, hrLine, Graphics.TEXT_JUSTIFY_CENTER);

        // Live ECG waveform strip (y = 69%..87%, x = 15%..85%)
        drawWaveform(dc, (w * 15) / 100, (h * 69) / 100, (w * 70) / 100, (h * 18) / 100);

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 88) / 100, Graphics.FONT_XTINY, "START:Retry", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function fmtSt(st as Number?) as String {
        return (st == null) ? "-" : st.toString();
    }

    private function drawWaveform(dc as Graphics.Dc, x0 as Number, y0 as Number, boxW as Number, boxH as Number) as Void {
        dc.setColor(0x27272A, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(x0, y0, boxW, boxH);

        var count = _probe.waveCount;
        if (count < 2) {
            return;
        }

        var len = _probe.WAVE_LEN;
        var buf = _probe.waveBuf;
        var startIdx = (_probe.waveHead - count + len) % len;

        var minV = buf[startIdx];
        var maxV = minV;
        for (var i = 1; i < count; i += 1) {
            var v = buf[(startIdx + i) % len];
            if (v < minV) {
                minV = v;
            }
            if (v > maxV) {
                maxV = v;
            }
        }

        var span = maxV - minV;
        if (span < 200) {
            var mid = (minV + maxV) / 2;
            minV = mid - 100;
            maxV = mid + 100;
            span = 200;
        }

        dc.setColor(0x5EEAD4, Graphics.COLOR_TRANSPARENT);
        var innerH = boxH - 4;
        var innerW = boxW - 4;
        var prevX = x0 + 2;
        var prevY = y0 + 2 + innerH - (((buf[startIdx] - minV) * innerH) / span);

        for (var j = 1; j < count; j += 1) {
            var val = buf[(startIdx + j) % len];
            var px = x0 + 2 + ((j * innerW) / (count - 1));
            var py = y0 + 2 + innerH - (((val - minV) * innerH) / span);
            dc.drawLine(prevX, prevY, px, py);
            prevX = px;
            prevY = py;
        }
    }
}

class ProbeDelegate extends WatchUi.BehaviorDelegate {
    private var _probe as PmdProbeBle;

    public function initialize(probe as PmdProbeBle) {
        BehaviorDelegate.initialize();
        _probe = probe;
    }

    public function onSelect() as Boolean {
        _probe.restart();
        WatchUi.requestUpdate();
        return true;
    }

    public function onBack() as Boolean {
        _probe.stop();
        return false;
    }
}
