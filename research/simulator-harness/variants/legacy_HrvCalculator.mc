import Toybox.Lang;
import Toybox.Math;

class HrvCalculator {
    private var _thresholdFrac as Float = 0.20f;
    private var _cleanRrs as Array<Float> = [] as Array<Float>;
    private var _recentWindow as Array<Float> = [] as Array<Float>;
    private var _prevWasClean as Boolean = false;
    private var _consecutiveRejects as Number = 0;
    private var _sumSqDiff as Float = 0.0f;
    private var _pairCount as Number = 0;
    private var _nn50Count as Number = 0;
    private var _totalBeats as Number = 0;
    private var _artifactCount as Number = 0;
    private var _minHr as Number = 0;
    private var _maxHr as Number = 0;
    private var _lastRr as Float = 0.0f;

    public function initialize(artifactThresholdPct as Number) {
        _thresholdFrac = artifactThresholdPct.toFloat() / 100.0f;
        reset();
    }

    public function reset() as Void {
        _cleanRrs = [] as Array<Float>;
        _recentWindow = [] as Array<Float>;
        _prevWasClean = false;
        _consecutiveRejects = 0;
        _sumSqDiff = 0.0f;
        _pairCount = 0;
        _nn50Count = 0;
        _totalBeats = 0;
        _artifactCount = 0;
        _minHr = 0;
        _maxHr = 0;
        _lastRr = 0.0f;
    }

    public function addBeat(rrMs as Float) as Boolean {
        _totalBeats += 1;

        // Physiological bounds check (30 - 200 bpm)
        if (rrMs < 300.0f || rrMs > 2000.0f) {
            _artifactCount += 1;
            _prevWasClean = false;
            return false;
        }

        // Local median filter once we have >= 3 recent clean beats
        var rejected = false;
        if (_recentWindow.size() >= 3) {
            var med = computeWindowMedian();
            if (med > 0.0f) {
                var dev = absFloat(rrMs - med) / med;
                if (dev > _thresholdFrac) {
                    rejected = true;
                }
            }
        }

        // Adjacent beat jump guard against isolated ectopics
        var addPair = false;
        var diff = 0.0f;
        if (!rejected && _prevWasClean && _cleanRrs.size() > 0) {
            var prevRr = _cleanRrs[_cleanRrs.size() - 1];
            diff = rrMs - prevRr;
            if (absFloat(diff) / prevRr > 0.25f) {
                rejected = true;
            } else {
                addPair = true;
            }
        }

        if (rejected) {
            _consecutiveRejects += 1;
            if (_consecutiveRejects >= 4) {
                // Re-seed window on sustained physiological HR shift without bridging across stale beats
                _recentWindow = [] as Array<Float>;
                _consecutiveRejects = 0;
                addPair = false;
            } else {
                _artifactCount += 1;
                _prevWasClean = false;
                return false;
            }
        } else {
            _consecutiveRejects = 0;
        }

        if (addPair) {
            _sumSqDiff += diff * diff;
            _pairCount += 1;
            if (absFloat(diff) > 50.0f) {
                _nn50Count += 1;
            }
        }

        _cleanRrs.add(rrMs);
        _lastRr = rrMs;
        _prevWasClean = true;

        _recentWindow.add(rrMs);
        if (_recentWindow.size() > 5) {
            _recentWindow = _recentWindow.slice(1, null) as Array<Float>;
        }

        var instHr = Math.round(60000.0f / rrMs).toNumber();
        if (_minHr == 0 || instHr < _minHr) {
            _minHr = instHr;
        }
        if (instHr > _maxHr) {
            _maxHr = instHr;
        }

        return true;
    }

    public function addGap() as Void {
        _prevWasClean = false;
    }

    public function getTotalBeats() as Number {
        return _totalBeats;
    }

    public function getValidBeats() as Number {
        return _cleanRrs.size();
    }

    public function getArtifactCount() as Number {
        return _artifactCount;
    }

    public function getArtifactPct() as Float {
        if (_totalBeats == 0) {
            return 0.0f;
        }
        return (_artifactCount.toFloat() * 100.0f) / _totalBeats.toFloat();
    }

    public function getLastRr() as Float {
        return _lastRr;
    }

    public function getLiveRmssd() as Float {
        if (_pairCount < 5) {
            return 0.0f;
        }
        return Math.sqrt(_sumSqDiff / _pairCount.toFloat()).toFloat();
    }

    public function computeResult(durationSec as Number, sensorType as String, sensorName as String) as HrvModels.HrvMeasurementResult {
        var res = new HrvModels.HrvMeasurementResult();
        res.durationSec = durationSec;
        res.sensorType = sensorType;
        res.sensorName = sensorName;
        res.totalBeats = _totalBeats;
        res.validBeats = _cleanRrs.size();
        res.artifactCount = _artifactCount;
        res.artifactPct = getArtifactPct();
        res.minHr = _minHr;
        res.maxHr = _maxHr;

        if (_cleanRrs.size() > 0) {
            var sumRr = 0.0f;
            for (var i = 0; i < _cleanRrs.size(); i++) {
                sumRr += _cleanRrs[i];
            }
            res.meanRr = sumRr / _cleanRrs.size().toFloat();
            if (res.meanRr > 0.0f) {
                res.rhr = 60000.0f / res.meanRr;
            }

            if (_cleanRrs.size() > 1) {
                var sumSqMean = 0.0f;
                for (var j = 0; j < _cleanRrs.size(); j++) {
                    var d = _cleanRrs[j] - res.meanRr;
                    sumSqMean += d * d;
                }
                res.sdnn = Math.sqrt(sumSqMean / (_cleanRrs.size() - 1).toFloat()).toFloat();
            }
        }

        if (_pairCount > 0) {
            res.rmssd = Math.sqrt(_sumSqDiff / _pairCount.toFloat()).toFloat();
            res.pnn50 = (_nn50Count.toFloat() * 100.0f) / _pairCount.toFloat();
            if (res.rmssd > 0.1f) {
                res.lnRmssd = Math.ln(res.rmssd).toFloat();
                var rawScore = (res.lnRmssd - 1.5f) * 2.0f;
                if (rawScore < 1.0f) {
                    rawScore = 1.0f;
                } else if (rawScore > 10.0f) {
                    rawScore = 10.0f;
                }
                res.score = rawScore;
            }
        }

        res.quality = classifyQuality(res.artifactPct, res.validBeats);
        return res;
    }

    public static function attachOrthostatic(
        supineRes as HrvModels.HrvMeasurementResult,
        standRes as HrvModels.HrvMeasurementResult,
        peakStandHr as Number
    ) as HrvModels.HrvMeasurementResult {
        supineRes.isOrthostatic = true;
        supineRes.standRmssd = standRes.rmssd;
        supineRes.standLnRmssd = standRes.lnRmssd;
        supineRes.standHr = standRes.rhr;
        supineRes.peakStandHr = (peakStandHr > standRes.maxHr) ? peakStandHr : standRes.maxHr;
        supineRes.orthoDeltaHr = standRes.rhr - supineRes.rhr;
        if (supineRes.rmssd > 0.1f) {
            supineRes.orthoRmssdRatio = standRes.rmssd / supineRes.rmssd;
        } else {
            supineRes.orthoRmssdRatio = 0.0f;
        }

        supineRes.totalBeats += standRes.totalBeats;
        supineRes.validBeats += standRes.validBeats;
        supineRes.artifactCount += standRes.artifactCount;
        if (supineRes.totalBeats > 0) {
            supineRes.artifactPct = (supineRes.artifactCount.toFloat() * 100.0f) / supineRes.totalBeats.toFloat();
        }
        if (standRes.quality > supineRes.quality) {
            supineRes.quality = standRes.quality;
        }
        supineRes.durationSec += standRes.durationSec;
        return supineRes;
    }

    private function classifyQuality(artPct as Float, validBeats as Number) as Number {
        if (validBeats < 20 || artPct > 10.0f) {
            return HrvModels.QUALITY_POOR;
        }
        if (artPct >= 5.0f) {
            return HrvModels.QUALITY_FAIR;
        }
        return HrvModels.QUALITY_GOOD;
    }

    private function computeWindowMedian() as Float {
        var n = _recentWindow.size();
        var sorted = [] as Array<Float>;
        for (var i = 0; i < n; i++) {
            sorted.add(_recentWindow[i]);
        }
        for (var i = 0; i < n - 1; i++) {
            for (var j = 0; j < n - i - 1; j++) {
                if (sorted[j] > sorted[j + 1]) {
                    var tmp = sorted[j];
                    sorted[j] = sorted[j + 1];
                    sorted[j + 1] = tmp;
                }
            }
        }
        if ((n % 2) == 1) {
            return sorted[n / 2];
        }
        return (sorted[n / 2 - 1] + sorted[n / 2]) / 2.0f;
    }

    private function absFloat(v as Float) as Float {
        return (v < 0.0f) ? -v : v;
    }
}
