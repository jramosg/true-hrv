import Toybox.Lang;
import Toybox.WatchUi;

class HistoryDelegate extends WatchUi.BehaviorDelegate {
    private var _view as HistoryView;

    public function initialize(view as HistoryView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onNextPage() as Boolean {
        _view.scrollDown();
        return true;
    }

    public function onPreviousPage() as Boolean {
        _view.scrollUp();
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.switchToView(new HomeView(), new HomeDelegate(), WatchUi.SLIDE_UP);
        return true;
    }
}
