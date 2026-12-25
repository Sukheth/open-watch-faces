import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// User settings. Each one is a number stored in Application.Properties:
// the three field slots hold a HorizonFields.FIELD_ value and the accent
// colour holds an index into ACCENT_COLORS. The same keys are exposed to the
// phone app through resources/settings/.
module HorizonSettings {

    const KEY_TOP_1 = "TopField1";
    const KEY_TOP_2 = "TopField2";
    const KEY_BOTTOM = "BottomField";
    const KEY_ACCENT = "AccentColor";

    // Same order as the Color strings in resources/strings/strings.xml
    const ACCENT_COLORS = [0xFF7A00, 0xFFD000, 0x30D158, 0x40A0FF, 0xFF453A, 0xFFFFFF] as Array<Number>;

    function defaultFor(key as String) as Number {
        if (key.equals(KEY_TOP_1)) {
            return HorizonFields.FIELD_TEMPERATURE;
        } else if (key.equals(KEY_TOP_2)) {
            return HorizonFields.FIELD_WIND;
        } else if (key.equals(KEY_BOTTOM)) {
            return HorizonFields.FIELD_SUN_EVENT;
        }
        return 0;
    }

    function countFor(key as String) as Number {
        return key.equals(KEY_ACCENT) ? ACCENT_COLORS.size() : HorizonFields.FIELD_COUNT;
    }

    // Stored value, or the default when it is missing or out of range
    function current(key as String) as Number {
        var value = null;
        try {
            value = Application.Properties.getValue(key);
        } catch (e) {
        }
        if (value instanceof Number && value >= 0 && value < countFor(key)) {
            return value;
        }
        return defaultFor(key);
    }

    function accentColor() as Number {
        return ACCENT_COLORS[current(KEY_ACCENT)];
    }

    // Display name of a value, for the on-watch menu
    function label(key as String, value as Number) as String {
        var ids;
        if (key.equals(KEY_ACCENT)) {
            ids = [Rez.Strings.ColorOrange, Rez.Strings.ColorYellow, Rez.Strings.ColorGreen,
                Rez.Strings.ColorBlue, Rez.Strings.ColorRed, Rez.Strings.ColorWhite];
        } else {
            ids = [Rez.Strings.FieldNone, Rez.Strings.FieldTemperature, Rez.Strings.FieldWind,
                Rez.Strings.FieldSunEvent, Rez.Strings.FieldHeartRate, Rez.Strings.FieldSteps,
                Rez.Strings.FieldCalories, Rez.Strings.FieldBattery, Rez.Strings.FieldHumidity,
                Rez.Strings.FieldRainChance, Rez.Strings.FieldFeelsLike, Rez.Strings.FieldFloors,
                Rez.Strings.FieldDistance, Rez.Strings.FieldAltitude];
        }
        return WatchUi.loadResource(ids[value]) as String;
    }
}
