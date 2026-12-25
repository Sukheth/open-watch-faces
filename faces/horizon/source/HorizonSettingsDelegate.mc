import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class HorizonSettingsDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    // Step the selected setting to its next choice and show the new value
    function onSelect(item as WatchUi.MenuItem) as Void {
        var key = item.getId() as String;
        var next = (HorizonSettings.current(key) + 1) % HorizonSettings.countFor(key);
        Application.Properties.setValue(key, next);
        item.setSubLabel(HorizonSettings.label(key, next));
        (Application.getApp() as HorizonApp).onSettingsChanged();
    }
}
