# Writing the face: lifecycle, always-on, data, settings

Contents:

1. Starter face
2. Lifecycle and update rates
3. Always-on mode on AMOLED watches
4. Every-second updates on MIP watches
5. Where data comes from (API level, permission, null handling)
6. Permissions a watch face may use
7. User settings (phone and on-watch)
8. Complications
9. Drawing reference

API levels below were read from the API docs bundled with SDK 9.2.0 (`<sdk>/doc/Toybox/`). Check there for anything not listed.

## 1. Starter face

`manifest.xml`:

```xml
<?xml version="1.0"?>
<iq:manifest version="3" xmlns:iq="http://www.garmin.com/xml/connectiq">
    <iq:application id="REPLACE_WITH_32_HEX_CHARS" type="watchface" name="@Strings.AppName"
                    entry="MyFaceApp" launcherIcon="@Drawables.LauncherIcon" minApiLevel="3.1.0">
        <iq:products>
            <iq:product id="fr965"/>
        </iq:products>
        <iq:permissions/>
        <iq:languages>
            <iq:language>eng</iq:language>
        </iq:languages>
        <iq:barrels/>
    </iq:application>
</iq:manifest>
```

`monkey.jungle`:

```
project.manifest = manifest.xml
base.sourcePath = source
```

`resources/strings/strings.xml` and `resources/drawables/drawables.xml`:

```xml
<strings><string id="AppName">My Face</string></strings>
```
```xml
<drawables><bitmap id="LauncherIcon" filename="launcher_icon.png"/></drawables>
```

`source/MyFaceApp.mc`:

```monkeyc
import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class MyFaceApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new MyFaceView()];
    }
}
```

`source/MyFaceView.mc`:

```monkeyc
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class MyFaceView extends WatchUi.WatchFace {

    private var _sleeping as Boolean = false;
    private var _burnInProtection as Boolean = false;

    function initialize() {
        WatchFace.initialize();
        var settings = System.getDeviceSettings();
        if (settings has :requiresBurnInProtection) {
            _burnInProtection = settings.requiresBurnInProtection;
        }
    }

    // Load fonts and bitmaps here, never in onUpdate.
    function onLayout(dc as Dc) as Void {
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var clock = System.getClockTime();
        var hour = clock.hour;
        if (!System.getDeviceSettings().is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var time = hour.format("%02d") + ":" + clock.min.format("%02d");

        if (_sleeping && _burnInProtection) {
            // always-on view: dim, thin, moved every minute
            var dx = ((clock.min % 3) - 1) * 4;
            var dy = (clock.min % 2 == 0) ? -4 : 4;
            dc.setColor(0x808080, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2 + dx, h / 2 + dy, Graphics.FONT_NUMBER_MILD, time,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h / 2, Graphics.FONT_NUMBER_HOT, time,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }
}
```

The SDK also ships templates in `<sdk>/bin/templates/watchface/` (`simple` and `settings`) and complete samples in `<sdk>/samples/` (`Analog` shows every-second updates, `ConfigurableWatchFace` shows settings).

## 2. Lifecycle and update rates

| Callback | When | Use it for |
|---|---|---|
| `initialize()` | Once, on creation | Cheap state only. |
| `onLayout(dc)` | Once, before the first draw | `WatchUi.loadResource` for fonts and bitmaps. |
| `onShow()` / `onHide()` | Face becomes visible / hidden | Rarely needed. |
| `onUpdate(dc)` | Once a minute asleep; once a second while awake | All drawing. |
| `onPartialUpdate(dc)` | Once a second while asleep, MIP watches only (API 2.3.0) | A tiny region such as seconds. See section 4. |
| `onEnterSleep()` | Watch drops to low power | Set a flag, stop timers, request an update. |
| `onExitSleep()` | Wrist gesture or button | Clear the flag, request an update. |

Garmin's wording: watch faces "spend the majority of the time in 'Sleep Mode'; in this mode, execution is restricted to updates once each minute, and cannot use timers or animations." After `onExitSleep()`, "updates will increase to once per second, and timers and animations are allowed" until `onEnterSleep()`. The awake period is typically about 10 seconds.

Consequences:

- Anything that changes faster than once a minute (seconds, live heart rate) is only current while awake.
- Cache anything expensive (sunrise times, formatted strings that change hourly) rather than recomputing each update.
- `System.println` works in the simulator for debugging but is not a user-visible output.

## 3. Always-on mode on AMOLED watches

On AMOLED watches the display normally turns off when the watch sleeps, but users can enable always-on, and many disable the wrist gesture. Garmin's UX guide says a face for AMOLED devices is expected to support always-on, so treat it as required for any AMOLED target.

The rules, from Garmin's AMOLED FAQ:

- **Original Venu:** "if more than 10% of the screen pixels are on or any pixel is on for longer than 3 minutes, the system will shut off the screen." A pixel counts as on when it is any colour but black.
- **Venu 2 and later:** "use less than 10% of the screen's luminance."
- In always-on mode the face updates once a minute and partial updates are not allowed.

Detecting the mode:

- `System.getDeviceSettings().requiresBurnInProtection` (API 3.0.12, guard with `has`) says the watch enforces the rules. Combine it with your own sleeping flag.
- `System.getDisplayMode()` (API 5.0.0, guard with `has`) returns `DISPLAY_MODE_HIGH_POWER`, `DISPLAY_MODE_LOW_POWER` or `DISPLAY_MODE_OFF` on newer watches.

How to draw the always-on view:

- Time only, or very little more. Drop icons, graphs and tick marks.
- Thin strokes: a light font weight, or outlines. A bold 100-pixel time alone can exceed 10% of a 454-pixel screen.
- Dim colour (mid grey such as `0x808080` or darker). Avoid white and blue; Garmin suggests light grey.
- Move everything every minute, up to about four pixels in any direction. A shift that steps `dx` through -4, 0, 4 and flips `dy` between -4 and 4 means strokes up to 4 px thick never light the same pixels two minutes running:

```monkeyc
var dx = ((clock.min % 3) - 1) * 4;
var dy = (clock.min % 2 == 0) ? -4 : 4;
```

- If you use a custom font, generate a separate thin, smaller one for this view and load it only when `requiresBurnInProtection` is true, to save memory elsewhere.

Checking it: the simulator's **View Screen Heat Map** command (File menu, enabled only for a watch face on a device with screen protection) simulates 24 hours in minutes. Without the simulator, `scripts/bmfont_preview.py` has `Canvas.lit_fraction()` to measure the lit share of a rendered always-on view.

MIP watches have none of these rules; draw the normal face while asleep.

## 4. Every-second updates on MIP watches

Since API 2.3.0, some devices call `onPartialUpdate(dc)` each second while asleep. It "has very strict limits set on execution time"; the UX guide gives 20 milliseconds. If the budget is exceeded over a minute, `WatchFaceDelegate.onPowerBudgetExceeded()` is called "and partial updates will stop executing for the remainder of the app life-cycle."

To stay inside the budget:

- Call `dc.setClip(x, y, w, h)` (API 2.3.0) to the smallest rectangle that changes. Every pixel in the clip counts as modified.
- Do no allocation and no data lookups there; only draw.
- For complex backgrounds, render once into a `BufferedBitmap` during `onUpdate` and copy from it.

This is not available in AMOLED always-on mode. Skip it unless the design really needs seconds while asleep.

## 5. Where data comes from

Every value below can be null or absent. Read it into a local variable, test the local, then use it (see `monkey-c.md` for why the local matters under strict type checking).

| Data | Call | API | Permission | Notes |
|---|---|---|---|---|
| Time | `System.getClockTime()` → `.hour`, `.min`, `.sec` | 1.0.0 | none | `hour` is 0 to 23; convert using `System.getDeviceSettings().is24Hour`. |
| Date | `Gregorian.info(Time.now(), Time.FORMAT_SHORT)` for numbers; `FORMAT_MEDIUM` for day and month names | 1.0.0 | none | Names follow the watch language; `.toUpper()` them if the font has no lowercase. |
| Battery | `System.getSystemStats().battery` (Float percent) | 1.0.0 | none | `.toNumber()` to drop decimals. |
| Steps, calories, distance | `ActivityMonitor.getInfo()` → `.steps`, `.calories`, `.distance` (centimetres) | 1.0.0 | none | Each nullable. |
| Floors climbed | `ActivityMonitor.getInfo().floorsClimbed` | 2.1.0 | none | Not on every watch; guard with `info has :floorsClimbed`. |
| Heart rate | `Activity.getActivityInfo().currentHeartRate`, falling back to `ActivityMonitor.getHeartRateHistory(1, true).next()` | 1.0.0 | none | The info object and the value can each be null; skip samples equal to `ActivityMonitor.INVALID_HR_SAMPLE`. |
| Altitude | `Activity.getActivityInfo().altitude` (metres) | 1.0.0 | none | Nullable. |
| Weather now | `Weather.getCurrentConditions()` → `.condition`, `.temperature` (Celsius), `.feelsLikeTemperature`, `.windSpeed` (m/s), `.windBearing` (degrees), `.relativeHumidity`, `.precipitationChance`, `.highTemperature`, `.lowTemperature`, `.observationLocationPosition` | 3.2.0 | none | Whole object null until the watch has synced weather from the phone. `cloudCover`, `dewPoint`, `pressure` are 5.1.0. `condition` is one of about 55 `Weather.CONDITION_*` constants; group them into a handful of icons. |
| Sunrise, sunset | `Weather.getSunrise(location, moment)`, `Weather.getSunset(...)` → `Time.Moment` | 3.3.0 | none | Needs a `Position.Location`: use `conditions.observationLocationPosition`, else `Activity.getActivityInfo().currentLocation`. Guard with `Weather has :getSunrise` if `minApiLevel` is 3.2.0. |
| VO2 max, profile data | `UserProfile.getProfile()` → `.vo2maxRunning`, `.restingHeartRate`, … | 1.0.0 | `UserProfile` | Nullable fields. |
| Training status, body battery, stress and other native widgets' values | Complications API, see section 8 | 4.2.0 | `ComplicationSubscriber` | The only route to several Garmin metrics. Acute load itself is not exposed. |
| Units | `System.getDeviceSettings()` → `.temperatureUnits`, `.distanceUnits`, `.elevationUnits`, `.paceUnits` | 1.0.0 | none | Compare with `System.UNIT_METRIC` / `System.UNIT_STATUTE`. Weather values always arrive metric. |
| Phone, notifications, alarms | `System.getDeviceSettings()` → `.phoneConnected`, `.notificationCount`, `.alarmCount` | check docs | none | API levels not verified here. |

Unit conversions worth copying: Fahrenheit = C × 9 / 5 + 32; km/h = m/s × 3.6; mph = m/s × 2.237; km = cm / 100000; miles = cm / 160934.4; feet = m × 3.28084. Compass point from a bearing: `["N","NE","E","SE","S","SW","W","NW"][((bearing + 22) / 45) % 8]`.

What a watch face cannot do: Garmin's app-type guide says watch faces "cannot access the compass, GPS, or other sensors." Its module table lists `Sensor`, `Position`, `Attention` and `Activity` as unavailable to watch faces, and warns that "a Toybox module requested for your app type that is outside this list will result in a Symbol Not Found error." In practice `Activity.getActivityInfo()` compiles for watch faces and is the standard way to read current heart rate, so it is used above; always handle a null result. This discrepancy between the table and practice was not resolved on a device in the work behind this skill.

## 6. Permissions a watch face may use

From the permission table in Garmin's manifest guide:

| Allowed | Notes |
|---|---|
| `Background` (2.3.0) | Background service, for example periodic web requests. |
| `Communications` | Needs `Background` as well: a watch face may only make web requests from its background process. |
| `ComplicationSubscriber` (4.1.0) | Read complications. |
| `Positioning` | Only widgets and apps may call `Position.enableLocationEvents()`; a face can read last known position. |
| `UserProfile` | Profile data such as VO2 max. |

Not allowed for watch faces: `Ant`, `BluetoothLowEnergy`, `ComplicationPublisher`, `DataFieldAlert`, `Fit`, `PersistedContent`, `Sensor`, `SensorHistory`, `SensorLogging`.

Declare each one as `<iq:uses-permission id="UserProfile"/>` inside `<iq:permissions>`. Request only what the code uses; users see the list at install.

## 7. User settings

Settings are numbers, booleans or strings stored as app properties. Define them once, read them in code, and offer two ways to change them.

`resources/settings/properties.xml` (defaults):

```xml
<properties>
    <property id="TopField" type="number">1</property>
    <property id="AccentColor" type="number">0</property>
    <property id="ShowSeconds" type="boolean">false</property>
</properties>
```

`resources/settings/settings.xml` (what the phone app shows):

```xml
<settings>
    <setting propertyKey="@Properties.TopField" title="@Strings.TopFieldTitle">
        <settingConfig type="list">
            <listEntry value="0">@Strings.FieldNone</listEntry>
            <listEntry value="1">@Strings.FieldSteps</listEntry>
        </settingConfig>
    </setting>
    <setting propertyKey="@Properties.ShowSeconds" title="@Strings.ShowSecondsTitle">
        <settingConfig type="boolean"/>
    </setting>
</settings>
```

Property types: number, long, float, double, boolean, string, array (arrays cannot be initialised in properties). Setting types: list, boolean, numeric, alphaNumeric, phone, email, url, date, password. A setting must be tied to a property. Groups cannot nest.

Reading (API 2.4.0). `getValue` returns a union type and throws for an unknown key, so validate:

```monkeyc
function setting(key as String, fallback as Number, count as Number) as Number {
    var value = null;
    try {
        value = Application.Properties.getValue(key);
    } catch (e) {
    }
    if (value instanceof Number && value >= 0 && value < count) {
        return value;
    }
    return fallback;
}
```

Read settings once into member variables (in `initialize` and again when they change), not on every `onUpdate`. Override `AppBase.onSettingsChanged()` to reload them and call `WatchUi.requestUpdate()`.

**Phone settings need a store install.** Garmin's docs describe beta apps as the way to "test app settings and Garmin Connect integration in production", which implies a sideloaded `.prg` cannot be configured from the phone. This was not tested on a device here, but plan for it: a face people sideload needs an on-watch route too.

**On-watch settings (API 3.2.0).** Watch faces "are not allowed to accept input or push views that would allow on device configuration"; instead, return a view from `AppBase.getSettingsView()`, and the system shows it under the watch-face menu. A `Menu2` (API 3.0.0) where selecting a row steps to the next choice is the smallest workable design:

```monkeyc
// in the AppBase subclass
function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
    return [new MySettingsMenu(), new MySettingsDelegate()];
}

class MySettingsMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "My Face"});
        addItem(new WatchUi.MenuItem("Top field", currentLabel("TopField"), "TopField", null));
    }
}

class MySettingsDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var key = item.getId() as String;
        var next = (setting(key, 0, FIELD_COUNT) + 1) % FIELD_COUNT;
        Application.Properties.setValue(key, next);
        item.setSubLabel(labelFor(key, next));
        (Application.getApp() as MyFaceApp).onSettingsChanged();
    }
}
```

Load menu labels with `WatchUi.loadResource(Rez.Strings.X) as String` rather than passing resource ids, which is the form that works across old and new API levels.

When settings store a choice as a number (an index or enum value), that number is persisted on users' watches. Only append new choices; never renumber.

**On-device watch-face editing (API 5.1.0, fēnix 8 and newer).** A newer, native-style editor: declare `<watchface-config>` in resources with `<styles>`, `<data><complication>` slots, `<dataColors>` and `<accentColors>`; read the active configuration with `WatchFaceConfig.getSettings(null)`. Users can keep up to four configurations per face. Treat it as an optional extra on top of properties, because it excludes most watches.

## 8. Complications

Complications (API 4.2.0, permission `ComplicationSubscriber`) expose values that native widgets and other apps publish. "Only watch faces can subscribe to complication information."

One-off read:

```monkeyc
private function trainingStatus() as String {
    try {
        var comp = Complications.getComplication(
            new Complications.Id(Complications.COMPLICATION_TYPE_TRAINING_STATUS));
        var value = comp.value;
        if (value != null) {
            return value.toString().toUpper();
        }
    } catch (e) {
        // ComplicationNotFoundException on watches without this complication
    }
    return "--";
}
```

For live updates, call `Complications.registerComplicationChangeCallback(method(:onComplicationChanged))` and `Complications.subscribeToUpdates(id)`. "All subscriptions are terminated when your app shuts down and must be re-done when your app is launched." Values arrive in metric base units (metres, m/s, Celsius, grams); convert for display.

`WatchFaceDelegate.onPress(clickEvent)` (API 4.2.0) with `Complications.exitTo(id)` lets a press-and-hold on a complication open its source app, on products that support it. It is the one form of input a watch face has.

## 9. Drawing reference

All on `Graphics.Dc`, coordinates from the top-left, integers preferred:

| Call | Notes |
|---|---|
| `setColor(foreground, background)` | Use `Graphics.COLOR_TRANSPARENT` as the background when drawing text over other things. |
| `clear()` | Fills with the background colour. |
| `drawText(x, y, font, text, justification)` | Justify with `TEXT_JUSTIFY_LEFT`, `_CENTER`, `_RIGHT`, optionally `| TEXT_JUSTIFY_VCENTER`. |
| `getTextWidthInPixels(text, font)`, `getFontHeight(font)` | For centring groups. |
| `fillRectangle(x, y, w, h)`, `drawRectangle`, `fillRoundedRectangle` | |
| `fillCircle(x, y, r)`, `drawCircle`, `fillEllipse(x, y, a, b)` | Centre and radii. |
| `fillPolygon([[x, y], ...])` | Points as `[x, y]` pairs. |
| `drawLine(x1, y1, x2, y2)`, `setPenWidth(w)` | Reset the pen width to 1 afterwards. |
| `drawArc(x, y, r, direction, startDegrees, endDegrees)` | API 1.2.0. 0° is 3 o'clock, 90° is 12 o'clock; direction is `Graphics.ARC_CLOCKWISE` or `ARC_COUNTER_CLOCKWISE`. |
| `drawBitmap(x, y, bitmap)` | `drawScaledBitmap` is API 4.0.0. |
| `setClip(x, y, w, h)` / `clearClip()` | API 2.3.0. |
| `setAntiAlias(true)` | API 3.2.0; smooths shapes on watches that support it. Guard with `dc has :setAntiAlias`. |
| `drawAngledText`, `drawRadialText` | API 4.2.1, vector fonts only. |

Drawing icons from shapes instead of bitmaps keeps them sharp at every screen size and costs no resource memory. Scale them from one size parameter.

To make text in two colours, draw two strings side by side, or overlay two fonts: a bitmap font is a one-channel mask, so a single glyph has a single colour.
