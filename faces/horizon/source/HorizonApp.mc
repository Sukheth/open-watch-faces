import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class HorizonApp extends Application.AppBase {

    private var _view as HorizonView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new HorizonView();
        _view = view;
        return [view];
    }

    // Called when settings change on the phone, and by the on-watch menu
    function onSettingsChanged() as Void {
        var view = _view;
        if (view != null) {
            view.loadSettings();
        }
        WatchUi.requestUpdate();
    }

    // On-watch settings, reached from the system watch-face menu
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        return [new HorizonSettingsMenu(), new HorizonSettingsDelegate()];
    }
}
