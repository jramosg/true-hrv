import Toybox.Lang;
import Toybox.WatchUi;

class SummaryDelegate extends WatchUi.BehaviorDelegate {
    private var _view as SummaryView;

    public function initialize(view as SummaryView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onNextPage() as Boolean {
        _view.nextPage();
        return true;
    }

    public function onPreviousPage() as Boolean {
        _view.prevPage();
        return true;
    }

    public function onSelect() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
