import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class H10EcgProbeApp extends Application.AppBase {
    private var _probe as PmdProbeBle? = null;

    public function initialize() {
        AppBase.initialize();
    }

    public function onStart(state as Dictionary?) as Void {
    }

    public function onStop(state as Dictionary?) as Void {
        var p = _probe;
        if (p != null) {
            p.stop();
        }
    }

    public function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var probe = new PmdProbeBle();
        _probe = probe;
        var view = new ProbeView(probe);
        var delegate = new ProbeDelegate(probe);
        probe.start();
        return [view, delegate];
    }
}
