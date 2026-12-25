import Toybox.Lang;
import Toybox.WatchUi;

// On-watch settings: one row per setting, showing its current value.
// Selecting a row steps to the next choice (see HorizonSettingsDelegate).
class HorizonSettingsMenu extends WatchUi.Menu2 {

    function initialize() {
        Menu2.initialize({:title => WatchUi.loadResource(Rez.Strings.SettingsTitle) as String});
        addSetting(HorizonSettings.KEY_TOP_1, WatchUi.loadResource(Rez.Strings.TopField1Title) as String);
        addSetting(HorizonSettings.KEY_TOP_2, WatchUi.loadResource(Rez.Strings.TopField2Title) as String);
        addSetting(HorizonSettings.KEY_BOTTOM, WatchUi.loadResource(Rez.Strings.BottomFieldTitle) as String);
        addSetting(HorizonSettings.KEY_ACCENT, WatchUi.loadResource(Rez.Strings.AccentColorTitle) as String);
    }

    private function addSetting(key as String, title as String) as Void {
        var value = HorizonSettings.current(key);
        addItem(new WatchUi.MenuItem(title, HorizonSettings.label(key, value), key, null));
    }
}
