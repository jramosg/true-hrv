import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class ValSimApp extends Application.AppBase {
    public function initialize() {
        AppBase.initialize();
    }

    public function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        return [new WatchUi.View()];
    }
}
