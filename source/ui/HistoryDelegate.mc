import Toybox.Lang;
import Toybox.WatchUi;

class HistoryDelegate extends WatchUi.BehaviorDelegate {
    private var _view as HistoryView;

    public function initialize(view as HistoryView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onNextPage() as Boolean {
        if (!_view.scrollDown()) {
            WatchUi.switchToView(new HomeView(), new HomeDelegate(), WatchUi.SLIDE_UP);
        }
        return true;
    }

    public function onPreviousPage() as Boolean {
        if (!_view.scrollUp()) {
            WatchUi.switchToView(new TrendsView(), new TrendsDelegate(), WatchUi.SLIDE_DOWN);
        }
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.switchToView(new HomeView(), new HomeDelegate(), WatchUi.SLIDE_UP);
        return true;
    }
}
