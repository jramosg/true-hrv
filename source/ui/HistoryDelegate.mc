import Toybox.Lang;
import Toybox.WatchUi;

class HistoryDelegate extends WatchUi.BehaviorDelegate {
    private var _view as HistoryView;
    private var _pushed as Boolean;
    private var _onChanged as Method?;
    private var _pendingDate as String? = null;

    public function initialize(view as HistoryView, pushed as Boolean, onChanged as Method?) {
        BehaviorDelegate.initialize();
        _view = view;
        _pushed = pushed;
        _onChanged = onChanged;
    }

    public function onNextPage() as Boolean {
        if (!_view.moveDown() && !_pushed) {
            WatchUi.switchToView(new HomeView(), new HomeDelegate(), WatchUi.SLIDE_UP);
        }
        return true;
    }

    public function onPreviousPage() as Boolean {
        if (!_view.moveUp() && !_pushed) {
            WatchUi.switchToView(new TrendsView(), new TrendsDelegate(), WatchUi.SLIDE_DOWN);
        }
        return true;
    }

    public function onSelect() as Boolean {
        promptDeleteSelected();
        return true;
    }

    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var coords = clickEvent.getCoordinates();
        if (_view.handleTapY(coords[1]) == 2) {
            promptDeleteSelected();
        }
        return true;
    }

    public function onMenu() as Boolean {
        var count = _view.getRecordCount();
        if (count == 0) {
            return true;
        }
        var rec = _view.getSelectedRecord();
        var menu = new WatchUi.Menu2({ :title => WatchUi.loadResource(Rez.Strings.HistoryMenuTitle) as String });
        if (rec != null) {
            var sub = HistoryStore.formatShortDate(rec.date) + " • " + rec.rmssd.format("%.0f") + "ms";
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource(Rez.Strings.DeleteReading) as String,
                sub,
                :delete_one,
                null
            ));
        }
        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.DeleteAllReadings) as String,
            SettingsMenu.readingsCountLabel(count),
            :delete_all,
            null
        ));
        WatchUi.pushView(menu, new HistoryActionsMenuDelegate(self), WatchUi.SLIDE_LEFT);
        return true;
    }

    public function onBack() as Boolean {
        if (_pushed) {
            _onChanged = null;
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        } else {
            WatchUi.switchToView(new HomeView(), new HomeDelegate(), WatchUi.SLIDE_UP);
        }
        return true;
    }

    public function promptDeleteSelected() as Void {
        var rec = _view.getSelectedRecord();
        if (rec == null) {
            return;
        }
        _pendingDate = rec.date;
        WatchUi.pushView(
            new WatchUi.Confirmation(Theme.formatDeleteConfirm(rec)),
            new ConfirmActionDelegate(method(:executeDeleteOne)),
            WatchUi.SLIDE_LEFT
        );
    }

    public function switchToConfirmDeleteSelected() as Void {
        var rec = _view.getSelectedRecord();
        if (rec == null) {
            return;
        }
        _pendingDate = rec.date;
        WatchUi.switchToView(
            new WatchUi.Confirmation(Theme.formatDeleteConfirm(rec)),
            new ConfirmActionDelegate(method(:executeDeleteOne)),
            WatchUi.SLIDE_IMMEDIATE
        );
    }

    public function switchToConfirmDeleteAll() as Void {
        var msgAll = WatchUi.loadResource(Rez.Strings.DeleteConfirmAll) as String;
        WatchUi.switchToView(
            new WatchUi.Confirmation(msgAll),
            new ConfirmActionDelegate(method(:executeDeleteAll)),
            WatchUi.SLIDE_IMMEDIATE
        );
    }

    public function executeDeleteOne() as Void {
        var d = _pendingDate;
        if (d != null) {
            HistoryStore.deleteRecord(d);
        }
        _pendingDate = null;
        _view.onDataChanged();
        if (_onChanged != null) {
            (_onChanged as Method).invoke();
        }
    }

    public function executeDeleteAll() as Void {
        _pendingDate = null;
        HistoryStore.clearAll();
        _view.onDataChanged();
        if (_onChanged != null) {
            (_onChanged as Method).invoke();
        }
    }
}

class HistoryActionsMenuDelegate extends WatchUi.Menu2InputDelegate {
    private var _parent as HistoryDelegate;

    public function initialize(parent as HistoryDelegate) {
        Menu2InputDelegate.initialize();
        _parent = parent;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :delete_one) {
            _parent.switchToConfirmDeleteSelected();
        } else if (id == :delete_all) {
            _parent.switchToConfirmDeleteAll();
        }
    }
}
