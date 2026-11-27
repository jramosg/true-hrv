import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

// Feeds fixed RR sequences to the REAL HrvCalculator and prints results.
// Output lines are prefixed VALSIM| so they can be grepped.
module Harness {
    const VERDICT_CHUNK = 100;
    const REPEAT_TIMING = 5;

    function hex32(f as Float) as String {
        var ba = new [4]b;
        ba.encodeNumber(f, Lang.NUMBER_FORMAT_FLOAT,
                        {:offset => 0, :endianness => Lang.ENDIAN_BIG});
        var s = "";
        for (var i = 0; i < 4; i++) {
            s += (ba[i] as Number).format("%02x");
        }
        return s;
    }

    function emit(logger as Test.Logger, line as String) as Void {
        System.println(line);
        logger.debug(line);
    }

    // One pass over the sequence. Returns the verdict string when
    // wantBits is true ("1" accepted, "0" rejected, "G" gap).
    function feed(calc as HrvCalculator, seq as Array<Float>,
                  wantBits as Boolean) as String {
        var bits = "";
        var n = seq.size();
        for (var i = 0; i < n; i++) {
            var v = seq[i];
            if (v < 0.0f) {
                calc.addGap();
                if (wantBits) { bits += "G"; }
            } else {
                var ok = calc.addBeat(v);
                if (wantBits) { bits += ok ? "1" : "0"; }
            }
        }
        return bits;
    }

    function runOne(name as String, seq as Array<Float>, thr as Number,
                    logger as Test.Logger) as Void {
        // Pass 1: timed, no string building
        var t0 = System.getTimer();
        for (var r = 0; r < REPEAT_TIMING; r++) {
            var c = new HrvCalculator(thr);
            feed(c, seq, false);
        }
        var t1 = System.getTimer();

        // Pass 2: the reported run (with verdict string)
        var calc = new HrvCalculator(thr);
        var bits = feed(calc, seq, true);
        var res = calc.computeResult(60, "BLE", "sim");
        var st = System.getSystemStats();

        var line = "VALSIM|" + name + "|" + thr
            + "|n=" + seq.size()
            + "|total=" + res.totalBeats
            + "|valid=" + res.validBeats
            + "|art=" + res.artifactCount
            + "|rmssd=" + res.rmssd.format("%.6f")
            + "|rmssdHex=" + hex32(res.rmssd)
            + "|ln=" + res.lnRmssd.format("%.6f")
            + "|score=" + res.score.format("%.6f")
            + "|rhr=" + res.rhr.format("%.6f")
            + "|sdnn=" + res.sdnn.format("%.6f")
            + "|pnn50=" + res.pnn50.format("%.6f")
            + "|meanRr=" + res.meanRr.format("%.6f")
            + "|minHr=" + res.minHr
            + "|maxHr=" + res.maxHr
            + "|artPct=" + res.artifactPct.format("%.6f")
            + "|quality=" + res.quality
            + "|live=" + calc.getLiveRmssd().format("%.6f")
            + "|lastRr=" + calc.getLastRr().format("%.6f")
            + "|ms5=" + (t1 - t0)
            + "|usedMem=" + st.usedMemory
            + "|totalMem=" + st.totalMemory;
        emit(logger, line);

        var n = bits.length();
        for (var off = 0; off < n; off += VERDICT_CHUNK) {
            var end = (off + VERDICT_CHUNK < n) ? (off + VERDICT_CHUNK) : n;
            emit(logger, "VALSIMBITS|" + name + "|" + thr + "|" + off + "|"
                 + bits.substring(off, end));
        }
    }

    function runAll(name as String, seq as Array<Float>,
                    logger as Test.Logger) as Boolean {
        var ths = Seqs.THRESHOLDS;
        for (var i = 0; i < ths.size(); i++) {
            runOne(name, seq, ths[i], logger);
        }
        return true;
    }
}
