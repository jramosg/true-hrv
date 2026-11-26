import Toybox.Lang;
import Toybox.WatchUi;

class TrendsDelegate extends WatchUi.BehaviorDelegate {
    public function initialize() {
        BehaviorDelegate.initialize();
    }

    public function onPreviousPage() as Boolean {
        WatchUi.switchToView(new HomeView(), new HomeDelegate(), WatchUi.SLIDE_DOWN);
        return true;
    }

    public function onNextPage() as Boolean {
        var hv = new HistoryView();
        WatchUi.switchToView(hv, new HistoryDelegate(hv), WatchUi.SLIDE_UP);
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.switchToView(new HomeView(), new HomeDelegate(), WatchUi.SLIDE_DOWN);
        return true;
    }
}
