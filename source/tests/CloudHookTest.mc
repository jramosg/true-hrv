import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

// The measurement loop calls Cloud.go for every beat, gap and phase. On the
// 128 KB watches that call lands in the one-function stub (CloudStub.mc); on the
// others it reaches the real client, which returns at once while the watch is
// not linked. Either way a hook must not keep or allocate memory per beat: the
// heap there is what the orthostatic path has to fit in.
// Run with ./scripts/test-watch.sh (the VM counts the bytes it really used).
(:test)
function cloudHooksDoNotGrowTheHeapPerBeat(logger as Test.Logger) as Boolean {
    var rrMs = 812.5f;
    // The first calls may load code or resolve symbols; measure after them.
    for (var i = 0; i < 50; i++) {
        Cloud.go(Cloud.OP_BEAT, rrMs, true);
        Cloud.go(Cloud.OP_GAP, null, null);
    }

    var before = System.getSystemStats().usedMemory;
    var startFree = System.getSystemStats().freeMemory;
    var lowestFree = startFree;
    var calls = 0;
    for (var i = 0; i < 20000; i++) {
        Cloud.go(Cloud.OP_BEAT, rrMs, (i % 7) != 0);
        Cloud.go(Cloud.OP_GAP, null, null);
        Cloud.go(Cloud.OP_PHASE, null, null);
        calls += 3;
        if (i % 250 == 0) {
            var free = System.getSystemStats().freeMemory;
            if (free < lowestFree) {
                lowestFree = free;
            }
        }
    }
    var after = System.getSystemStats().usedMemory;
    var growth = after - before;
    var dip = startFree - lowestFree;
    logger.debug(calls + " hook calls: used memory " + before + " -> " + after
        + " (" + growth + " bytes), lowest sampled free memory was " + dip
        + " bytes below the start");
    // The Stats object that getSystemStats returns is itself a few bytes; a
    // real per-beat allocation would show as growth, not as this noise.
    return growth <= 64;
}
