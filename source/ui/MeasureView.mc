import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

class MeasureView extends WatchUi.View {
    const STATE_SEARCHING = 0;
    const STATE_WARMUP = 1;
    const STATE_RECORDING = 2;
    const STATE_STAND_UP = 3;
    const STATE_STANDING = 4;
    const STATE_ERROR_NO_RR = 5;

    private const STAND_TRANSITION_SEC = 15;

    private var _sensorMgr as SensorManager;
    private var _supineCalc as HrvCalculator;
    private var _standCalc as HrvCalculator;
    private var _fitRecorder as FitRecorder;
    private var _timer as Timer.Timer? = null;

    private var _state as Number = STATE_SEARCHING;
    private var _isOrtho as Boolean = false;
    private var _warmupSec as Number = 10;
    private var _recordSec as Number = 60;
    private var _orthoPhaseSec as Number = 120;
    private var _guidedBreathing as Boolean = false;

    private var _phaseElapsed as Number = 0;
    private var _searchTicks as Number = 0;
    private var _liveHr as Number = 0;
    private var _liveRr as Float = 0.0f;
    private var _peakStandHr as Number = 0;
    private var _sensorSource as String = "";
    private var _sensorLabel as String = "";
    private var _beatFlash as Boolean = false;
    private var _cancelArmed as Boolean = false;
    private var _completed as Boolean = false;
    private var _started as Boolean = false;

    public function initialize() {
        View.initialize();
        var artPct = AppConfig.getArtifactThresholdPct();
        _isOrtho = (AppConfig.getProtocolType() == HrvModels.PROTOCOL_ORTHO);
        _warmupSec = AppConfig.getWarmupSec();
        _recordSec = AppConfig.getMeasureDurationSec();
        _orthoPhaseSec = AppConfig.getOrthoPhaseSec();
        _guidedBreathing = AppConfig.isGuidedBreathing();

        _supineCalc = new HrvCalculator(artPct);
        _standCalc = new HrvCalculator(artPct);
        _fitRecorder = new FitRecorder();
        _sensorMgr = new SensorManager(self);
    }

    public function onShow() as Void {
        if (!_started) {
            _started = true;
            _sensorMgr.start(AppConfig.getSensorMode());
            var t = new Timer.Timer();
            _timer = t;
            t.start(method(:onTick), 1000, true);
        }
    }

    public function onHide() as Void {
        if (!_completed) {
            stopHardware(true);
        }
    }

    public function onBackPressed() as Boolean {
        if (_state == STATE_SEARCHING || _state == STATE_ERROR_NO_RR) {
            cancelAndExit();
            return true;
        }
        if (_cancelArmed) {
            cancelAndExit();
        } else {
            _cancelArmed = true;
            WatchUi.requestUpdate();
        }
        return true;
    }

    public function cancelAndExit() as Void {
        _completed = true;
        stopHardware(true);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    private function stopHardware(discardFit as Boolean) as Void {
        var t = _timer;
        if (t != null) {
            t.stop();
            _timer = null;
        }
        _sensorMgr.stop();
        if (discardFit) {
            _fitRecorder.discard();
        }
    }

    // --- SensorManager callbacks ---

    public function onSensorStatusChanged(status as Number, source as String, label as String) as Void {
        _sensorSource = source;
        _sensorLabel = label;

        if (status == _sensorMgr.STATUS_ERROR_NO_RR) {
            _state = STATE_ERROR_NO_RR;
            vibratePulse(80, 250);
        } else if (status == _sensorMgr.STATUS_CONNECTED && _state == STATE_SEARCHING) {
            vibratePulse(60, 120);
            enterWarmupOrRecording();
        }
        WatchUi.requestUpdate();
    }

    public function onSensorBeat(hrBpm as Number, rrMs as Float, source as String, label as String) as Void {
        _liveHr = hrBpm;
        _liveRr = rrMs;
        _sensorSource = source;
        _sensorLabel = label;
        _beatFlash = !_beatFlash;

        if (_state == STATE_SEARCHING) {
            vibratePulse(60, 120);
            enterWarmupOrRecording();
        } else if (_state == STATE_RECORDING) {
            if (_supineCalc.addBeat(rrMs)) {
                _fitRecorder.recordBeat(rrMs);
            }
        } else if (_state == STATE_STAND_UP) {
            if (hrBpm > _peakStandHr) {
                _peakStandHr = hrBpm;
            }
        } else if (_state == STATE_STANDING) {
            if (_phaseElapsed <= 30 && hrBpm > _peakStandHr) {
                _peakStandHr = hrBpm;
            }
            if (_standCalc.addBeat(rrMs)) {
                _fitRecorder.recordBeat(rrMs);
            }
        }
        WatchUi.requestUpdate();
    }

    public function onSensorBeatGap() as Void {
        if (_state == STATE_RECORDING) {
            _supineCalc.addGap();
        } else if (_state == STATE_STANDING) {
            _standCalc.addGap();
        }
    }

    private function enterWarmupOrRecording() as Void {
        _phaseElapsed = 0;
        if (_warmupSec > 0) {
            _state = STATE_WARMUP;
        } else {
            startSupineRecording();
        }
    }

    private function startSupineRecording() as Void {
        _state = STATE_RECORDING;
        _phaseElapsed = 0;
        _supineCalc.reset();
        _fitRecorder.start(_isOrtho);
        vibratePulse(70, 150);
    }

    public function onTick() as Void {
        if (_cancelArmed && (_phaseElapsed % 3 == 0)) {
            _cancelArmed = false;
        }

        if (_state == STATE_SEARCHING) {
            _searchTicks += 1;
        } else if (_state == STATE_WARMUP) {
            _phaseElapsed += 1;
            if (_phaseElapsed >= _warmupSec) {
                startSupineRecording();
            }
        } else if (_state == STATE_RECORDING) {
            _phaseElapsed += 1;
            var target = _isOrtho ? _orthoPhaseSec : _recordSec;
            if (_phaseElapsed >= target) {
                if (_isOrtho) {
                    _state = STATE_STAND_UP;
                    _phaseElapsed = 0;
                    _peakStandHr = _liveHr;
                    _fitRecorder.markLap();
                    vibrateDouble();
                } else {
                    finishMeasurement();
                    return;
                }
            }
        } else if (_state == STATE_STAND_UP) {
            _phaseElapsed += 1;
            if (_phaseElapsed >= STAND_TRANSITION_SEC) {
                _state = STATE_STANDING;
                _phaseElapsed = 0;
                _standCalc.reset();
                vibratePulse(70, 160);
            }
        } else if (_state == STATE_STANDING) {
            _phaseElapsed += 1;
            if (_phaseElapsed >= _orthoPhaseSec) {
                finishMeasurement();
                return;
            }
        }

        WatchUi.requestUpdate();
    }

    private function finishMeasurement() as Void {
        _completed = true;
        stopHardware(false);
        vibrateDouble();

        var dur = _isOrtho ? _orthoPhaseSec : _recordSec;
        var result = _supineCalc.computeResult(dur, _sensorSource, _sensorLabel);
        if (_isOrtho) {
            var standRes = _standCalc.computeResult(_orthoPhaseSec, _sensorSource, _sensorLabel);
            result = HrvCalculator.attachOrthostatic(result, standRes, _peakStandHr);
        }

        var qView = new QuestionnaireView(result);
        var qDelegate = new QuestionnaireDelegate(qView, result, _fitRecorder);
        WatchUi.switchToView(qView, qDelegate, WatchUi.SLIDE_LEFT);
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var minDim = (w < h) ? w : h;

        dc.setColor(Theme.BG, Theme.BG);
        dc.clear();

        if (_state == STATE_ERROR_NO_RR) {
            drawNoRrError(dc, cx, h, minDim);
            return;
        }

        if (_state == STATE_SEARCHING) {
            drawSearching(dc, cx, cy, h, minDim);
            return;
        }

        if (_state == STATE_WARMUP) {
            var prog = (_warmupSec > 0) ? (_phaseElapsed.toFloat() / _warmupSec.toFloat()) : 1.0f;
            Theme.drawProgressRing(dc, cx, cy, (minDim / 2) - 4, 6, prog, Theme.BLUE);
            drawSensorBadge(dc, cx, h);

            dc.setColor(Theme.BLUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.22f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.MeasureWarmup) as String, Graphics.TEXT_JUSTIFY_CENTER);

            var rem = _warmupSec - _phaseElapsed;
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.35f).toNumber(), Graphics.FONT_NUMBER_MEDIUM, rem.toString() + "s", Graphics.TEXT_JUSTIFY_CENTER);

            drawLiveHrRr(dc, cx, h);
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.78f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.MeasureHoldStill) as String, Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        if (_state == STATE_STAND_UP) {
            var progStand = _phaseElapsed.toFloat() / STAND_TRANSITION_SEC.toFloat();
            Theme.drawProgressRing(dc, cx, cy, (minDim / 2) - 4, 8, progStand, Theme.AMBER);

            dc.setColor(Theme.AMBER, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.22f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.MeasureStandUp) as String, Graphics.TEXT_JUSTIFY_CENTER);

            var remStand = STAND_TRANSITION_SEC - _phaseElapsed;
            dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.36f).toNumber(), Graphics.FONT_NUMBER_MEDIUM, remStand.toString() + "s", Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.62f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.MeasureStandPrompt) as String, Graphics.TEXT_JUSTIFY_CENTER);

            dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.75f).toNumber(), Graphics.FONT_XTINY, "HR " + _liveHr.toString() + " (Peak " + _peakStandHr.toString() + ")", Graphics.TEXT_JUSTIFY_CENTER);
            return;
        }

        // STATE_RECORDING or STATE_STANDING
        var targetSec = (_state == STATE_STANDING || _isOrtho) ? _orthoPhaseSec : _recordSec;
        var progRec = (_phaseElapsed.toFloat() / targetSec.toFloat());
        var ringClr = (_state == STATE_STANDING) ? Theme.CYAN : Theme.GREEN;
        Theme.drawProgressRing(dc, cx, cy, (minDim / 2) - 4, 7, progRec, ringClr);

        if (_guidedBreathing && _state == STATE_RECORDING) {
            drawBreathingCue(dc, cx, h);
        } else {
            drawSensorBadge(dc, cx, h);
        }

        var phaseTitle = WatchUi.loadResource(Rez.Strings.MeasureRecording) as String;
        if (_isOrtho) {
            phaseTitle = (_state == STATE_STANDING)
                ? (WatchUi.loadResource(Rez.Strings.MeasureStanding) as String)
                : (WatchUi.loadResource(Rez.Strings.MeasureSupine) as String);
        }
        dc.setColor(ringClr, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.21f).toNumber(), Graphics.FONT_XTINY, phaseTitle, Graphics.TEXT_JUSTIFY_CENTER);

        var remSec = targetSec - _phaseElapsed;
        if (remSec < 0) { remSec = 0; }
        var mins = remSec / 60;
        var secs = remSec % 60;
        var timeStr = mins.toString() + ":" + secs.format("%02d");

        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.31f).toNumber(), Graphics.FONT_NUMBER_MILD, timeStr, Graphics.TEXT_JUSTIFY_CENTER);

        drawLiveHrRr(dc, cx, h);

        var activeCalc = (_state == STATE_STANDING) ? _standCalc : _supineCalc;
        var liveRmssd = activeCalc.getLiveRmssd();
        var rmssdTxt = (liveRmssd > 0.0f) ? ("rMSSD " + liveRmssd.format("%.0f") + " ms") : "rMSSD --";
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.67f).toNumber(), Graphics.FONT_XTINY, rmssdTxt, Graphics.TEXT_JUSTIFY_CENTER);

        if (_cancelArmed) {
            dc.setColor(Theme.RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.80f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.MeasureCancelConfirm) as String, Graphics.TEXT_JUSTIFY_CENTER);
        } else {
            var statsTxt = activeCalc.getValidBeats().toString() + " " +
                (WatchUi.loadResource(Rez.Strings.MeasureBeats) as String) + " • " +
                activeCalc.getArtifactCount().toString() + " " +
                (WatchUi.loadResource(Rez.Strings.MeasureArtifacts) as String);
            dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, (h * 0.80f).toNumber(), Graphics.FONT_XTINY, statsTxt, Graphics.TEXT_JUSTIFY_CENTER);
        }
    }

    private function drawSearching(dc as Graphics.Dc, cx as Number, cy as Number, h as Number, minDim as Number) as Void {
        var step = _searchTicks % 3;
        dc.setPenWidth(3);
        dc.setColor((step == 0) ? Theme.CYAN : Theme.TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, (minDim * 0.18f).toNumber());
        dc.setColor((step == 1) ? Theme.CYAN : Theme.TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, (minDim * 0.30f).toNumber());
        dc.setColor((step == 2) ? Theme.CYAN : Theme.TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, (minDim * 0.42f).toNumber());

        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.22f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.MeasureSearching) as String, Graphics.TEXT_JUSTIFY_CENTER);

        var radios = "";
        if (_sensorMgr.isAntActive()) { radios += "ANT+"; }
        if (_sensorMgr.isBleActive()) {
            if (radios.length() > 0) { radios += "  •  "; }
            radios += "BLE";
        }
        dc.setColor(Theme.CYAN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.45f).toNumber(), Graphics.FONT_XTINY, radios, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.72f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.MeasureSearchingHint) as String, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawNoRrError(dc as Graphics.Dc, cx as Number, h as Number, minDim as Number) as Void {
        Theme.drawProgressRing(dc, cx, h / 2, (minDim / 2) - 4, 6, 1.0f, Theme.RED);
        dc.setColor(Theme.RED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.26f).toNumber(), Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.MeasureErrNoRrTitle) as String, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.44f).toNumber(), Graphics.FONT_XTINY, _sensorLabel, Graphics.TEXT_JUSTIFY_CENTER);

        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.58f).toNumber(), Graphics.FONT_XTINY, WatchUi.loadResource(Rez.Strings.MeasureErrNoRrDesc) as String, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawSensorBadge(dc as Graphics.Dc, cx as Number, h as Number) as Void {
        var badge = (_sensorLabel.length() > 0) ? _sensorLabel : _sensorSource;
        if (badge.length() > 18) {
            var sub = badge.substring(0, 18);
            if (sub != null) { badge = sub; }
        }
        dc.setColor(Theme.MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.11f).toNumber(), Graphics.FONT_XTINY, badge, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawLiveHrRr(dc as Graphics.Dc, cx as Number, h as Number) as Void {
        var dotColor = _beatFlash ? Theme.RED : 0x661111;
        var y = (h * 0.56f).toNumber();
        dc.setColor(dotColor, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx - 56, y + 10, 5);

        var hrStr = (_liveHr > 0) ? (_liveHr.toString() + " bpm") : "-- bpm";
        var rrStr = (_liveRr > 0.0f) ? (_liveRr.format("%.0f") + " ms") : "-- ms";
        dc.setColor(Theme.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 6, y, Graphics.FONT_XTINY, hrStr + "  •  " + rrStr, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawBreathingCue(dc as Graphics.Dc, cx as Number, h as Number) as Void {
        var cycle = _phaseElapsed % 10; // 4s inhale, 6s exhale (6 breaths/min)
        var isInhale = (cycle < 4);
        var label = isInhale
            ? (WatchUi.loadResource(Rez.Strings.MeasureInhale) as String)
            : (WatchUi.loadResource(Rez.Strings.MeasureExhale) as String);
        dc.setColor(isInhale ? Theme.CYAN : Theme.BLUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.11f).toNumber(), Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function vibratePulse(duty as Number, ms as Number) as Void {
        if (Attention has :vibrate) {
            try {
                Attention.vibrate([new Attention.VibeProfile(duty, ms)]);
            } catch (ex) {
            }
        }
    }

    private function vibrateDouble() as Void {
        if (Attention has :vibrate) {
            try {
                Attention.vibrate([
                    new Attention.VibeProfile(80, 180),
                    new Attention.VibeProfile(0, 120),
                    new Attention.VibeProfile(100, 250)
                ]);
            } catch (ex) {
            }
        }
    }
}
