import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

(:test)
function t_paced_clean(logger as Test.Logger) as Boolean {
    return Harness.runAll("paced_clean", Seqs.paced_clean(), logger);
}

(:test)
function t_spont_clean(logger as Test.Logger) as Boolean {
    return Harness.runAll("spont_clean", Seqs.spont_clean(), logger);
}

(:test)
function t_lowhrv_clean(logger as Test.Logger) as Boolean {
    return Harness.runAll("lowhrv_clean", Seqs.lowhrv_clean(), logger);
}

(:test)
function t_paced_artifacts(logger as Test.Logger) as Boolean {
    return Harness.runAll("paced_artifacts", Seqs.paced_artifacts(), logger);
}

(:test)
function t_spont_artifacts(logger as Test.Logger) as Boolean {
    return Harness.runAll("spont_artifacts", Seqs.spont_artifacts(), logger);
}

(:test)
function t_lowhrv_artifacts(logger as Test.Logger) as Boolean {
    return Harness.runAll("lowhrv_artifacts", Seqs.lowhrv_artifacts(),
                          logger);
}

(:test)
function t_hr_step(logger as Test.Logger) as Boolean {
    return Harness.runAll("hr_step", Seqs.hr_step(), logger);
}

(:test)
function t_ectopy_heavy(logger as Test.Logger) as Boolean {
    return Harness.runAll("ectopy_heavy", Seqs.ectopy_heavy(), logger);
}

(:test)
function t_fast_startup_art(logger as Test.Logger) as Boolean {
    return Harness.runAll("fast_startup_art", Seqs.fast_startup_art(),
                          logger);
}

(:test)
function t_lowhrv_ectopics(logger as Test.Logger) as Boolean {
    return Harness.runAll("lowhrv_ectopics", Seqs.lowhrv_ectopics(), logger);
}

(:test)
function t_midhrv_gate(logger as Test.Logger) as Boolean {
    return Harness.runAll("midhrv_gate", Seqs.midhrv_gate(), logger);
}

(:test)
function t_highrsa_ectopics(logger as Test.Logger) as Boolean {
    return Harness.runAll("highrsa_ectopics", Seqs.highrsa_ectopics(),
                          logger);
}

// Heap footprint of one calculator fed the longest sequence (397 beats).
// The input array is built BEFORE the first reading so it is excluded.
(:test)
function t_memory(logger as Test.Logger) as Boolean {
    var seq = Seqs.spont_artifacts();
    var s0 = System.getSystemStats().usedMemory;
    var calc = new HrvCalculator(20);
    var s1 = System.getSystemStats().usedMemory;
    Harness.feed(calc, seq, false);
    var s2 = System.getSystemStats().usedMemory;
    var res = calc.computeResult(60, "BLE", "sim");
    var s3 = System.getSystemStats().usedMemory;
    Harness.emit(logger, "VALMEM|before=" + s0 + "|afterNew=" + s1
                 + "|afterFeed=" + s2 + "|afterResult=" + s3
                 + "|valid=" + res.validBeats
                 + "|totalMem=" + System.getSystemStats().totalMemory);
    return true;
}
