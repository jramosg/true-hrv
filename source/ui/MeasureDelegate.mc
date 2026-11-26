import Toybox.Lang;
import Toybox.WatchUi;

class MeasureDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MeasureView;

    public function initialize(view as MeasureView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onBack() as Boolean {
        return _view.onBackPressed();
    }
}
