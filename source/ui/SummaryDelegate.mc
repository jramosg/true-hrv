import Toybox.Lang;
import Toybox.WatchUi;

class SummaryDelegate extends WatchUi.BehaviorDelegate {
    private var _view as SummaryView;

    public function initialize(view as SummaryView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onNextPage() as Boolean {
        if (!_view.isDeleted()) {
            _view.nextPage();
        }
        return true;
    }

    public function onPreviousPage() as Boolean {
        if (!_view.isDeleted()) {
            _view.prevPage();
        }
        return true;
    }

    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        if (_view.isDeleted()) {
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return true;
        }
        return false;
    }

    public function onMenu() as Boolean {
        if (_view.isDeleted()) {
            return true;
        }
        WatchUi.pushView(
            new WatchUi.Confirmation(Theme.formatDeleteConfirm(_view.getRecord())),
            new ConfirmActionDelegate(method(:executeDelete)),
            WatchUi.SLIDE_LEFT
        );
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

    public function executeDelete() as Void {
        HistoryStore.deleteRecord(_view.getRecord().date);
        _view.markDeleted();
    }
}
