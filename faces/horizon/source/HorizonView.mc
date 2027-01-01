import Toybox.Activity;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// Digital face with weather on top, a large time with an accent-coloured
// colon, the date and battery below it, and a curve showing the sun's path
// through the day. Three field slots and the accent colour are user settings.
//
// Every position is a fraction of the screen width, and the bitmap fonts are
// generated per screen size, so the layout is the same on every watch. On
// screens taller than they are wide, the square layout is centred vertically.
class HorizonView extends WatchUi.WatchFace {

    private const DIM = 0x555555;
    private const AOD_COLOR = 0x808080;
    private const MINUTES_PER_DAY = 1440;

    private var _sleeping as Boolean = false;
    private var _burnInProtection as Boolean = false;

    // System fonts are placeholders until onLayout loads the bitmap fonts
    private var _timeFont as FontType = Graphics.FONT_NUMBER_HOT;
    private var _smallFont as FontType = Graphics.FONT_XTINY;
    private var _aodFont as FontType = Graphics.FONT_NUMBER_MILD;

    // Settings, cached by loadSettings()
    private var _topField1 as Number = HorizonFields.FIELD_TEMPERATURE;
    private var _topField2 as Number = HorizonFields.FIELD_WIND;
    private var _bottomField as Number = HorizonFields.FIELD_SUN_EVENT;
    private var _accent as Number = 0xFF7A00;

    // Sunrise and sunset as minutes after midnight, or -1 when unknown.
    // Recalculated when the hour changes.
    private var _sunrise as Number = -1;
    private var _sunset as Number = -1;
    private var _sunHour as Number = -1;

    function initialize() {
        WatchFace.initialize();
        _burnInProtection = FaceKit.AlwaysOn.isRequired();
        loadSettings();
    }

    function onLayout(dc as Dc) as Void {
        _timeFont = WatchUi.loadResource(Rez.Fonts.Time) as FontType;
        _smallFont = WatchUi.loadResource(Rez.Fonts.Small) as FontType;
        if (_burnInProtection) {
            _aodFont = WatchUi.loadResource(Rez.Fonts.Aod) as FontType;
        }
    }

    function loadSettings() as Void {
        _topField1 = HorizonSettings.current(HorizonSettings.KEY_TOP_1);
        _topField2 = HorizonSettings.current(HorizonSettings.KEY_TOP_2);
        _bottomField = HorizonSettings.current(HorizonSettings.KEY_BOTTOM);
        _accent = HorizonSettings.accentColor();
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var cx = w / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var clock = System.getClockTime();
        var is24Hour = System.getDeviceSettings().is24Hour;
        var hour = clock.hour;
        if (!is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        var hours = hour.format("%02d");
        var minutes = clock.min.format("%02d");
        // The layout is a w-by-w square; on taller screens it is centred vertically
        var originY = (dc.getHeight() - w) / 2;
        var timeY = originY + w * 415 / 1000;

        // AMOLED always-on view: thin dim time only, moved every minute
        if (_sleeping && _burnInProtection) {
            var shift = FaceKit.AlwaysOn.shift(clock.min);
            dc.setColor(AOD_COLOR, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx + shift[0], timeY + shift[1], _aodFont, hours + ":" + minutes,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var weather = Weather.getCurrentConditions();
        updateSun(weather, clock.hour);
        var nowMinutes = clock.hour * 60 + clock.min;
        var sunEvent = nextSunEvent(nowMinutes, is24Hour);

        drawTicks(dc, w);

        // top: weather icon, then two field slots stacked to its right
        var iconR = w * 55 / 1000;
        HorizonIcons.drawWeather(dc, weather != null ? weather.condition : null,
            w * 36 / 100, originY + w * 215 / 1000, iconR, _accent);
        drawSlot(dc, w, _topField1, w * 46 / 100, originY + w * 185 / 1000, false, weather, sunEvent);
        drawSlot(dc, w, _topField2, w * 46 / 100, originY + w * 250 / 1000, false, weather, sunEvent);

        // time: hours and minutes either side of an accent-coloured colon
        var gap = w * 3 / 100;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - gap, timeY, _timeFont, hours, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx + gap, timeY, _timeFont, minutes, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, timeY, _timeFont, ":", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // date and battery bars
        var rowY = originY + w * 590 / 1000;
        var date = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var shortDate = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 55 / 100, rowY, _smallFont,
            (date.day_of_week as String).toUpper() + "  " + shortDate.month + "/" + shortDate.day,
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        drawBatteryBars(dc, w, w * 60 / 100, rowY);

        drawSunGraph(dc, w, originY, nowMinutes);

        // bottom field slot, centred
        drawSlot(dc, w, _bottomField, cx, originY + w * 845 / 1000, true, weather, sunEvent);
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    // Small marks at 12, 3, 6 and 9 o'clock
    private function drawTicks(dc as Dc, w as Number) as Void {
        var len = w * 25 / 1000;
        var thick = w * 12 / 1000 + 1;
        var margin = w * 15 / 1000;
        var h = dc.getHeight();
        var midX = w / 2 - thick / 2;
        var midY = h / 2 - thick / 2;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(midX, margin, thick, len);
        dc.fillRectangle(midX, h - margin - len, thick, len);
        dc.fillRectangle(margin, midY, len, thick);
        dc.fillRectangle(w - margin - len, midY, len, thick);
    }

    // One field: accent icon followed by white text. Left-aligned at x, or
    // centred on x when centred is true.
    private function drawSlot(dc as Dc, w as Number, field as Number, x as Number, y as Number, centred as Boolean,
            weather as Weather.CurrentConditions?, sunEvent as String) as Void {
        if (field == HorizonFields.FIELD_NONE) {
            return;
        }
        var text = HorizonFields.value(field, weather, sunEvent);
        var s = w * 28 / 1000;      // icon half-size
        var spacing = w * 2 / 100;  // between icon and text
        var left = x;
        if (centred) {
            left = x - (2 * s + spacing + dc.getTextWidthInPixels(text, _smallFont)) / 2;
        }
        dc.setColor(_accent, Graphics.COLOR_TRANSPARENT);
        HorizonIcons.drawField(dc, field, left + s, y, s);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + 2 * s + spacing, y, _smallFont, text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Five bars, one lit per 20% of charge (at least one while above empty)
    private function drawBatteryBars(dc as Dc, w as Number, x as Number, y as Number) as Void {
        var barW = w * 14 / 1000 + 1;
        var barH = w * 42 / 1000;
        var gap = w * 9 / 1000 + 1;
        var lit = (System.getSystemStats().battery.toNumber() + 19) / 20;
        for (var i = 0; i < 5; i++) {
            dc.setColor(i < lit ? Graphics.COLOR_WHITE : DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x + i * (barW + gap), y - barH / 2, barW, barH);
        }
    }

    // Looks up today's sunrise and sunset once an hour. They need a location:
    // the weather observation point, or failing that the last known position.
    private function updateSun(weather as Weather.CurrentConditions?, hour as Number) as Void {
        if (_sunHour == hour) {
            return;
        }
        _sunrise = -1;
        _sunset = -1;
        var location = weather != null ? weather.observationLocationPosition : null;
        if (location == null) {
            var info = Activity.getActivityInfo();
            location = info != null ? info.currentLocation : null;
        }
        if (location == null) {
            return; // no location yet: try again on the next update
        }
        querySunTimes(location);
        _sunHour = hour;
    }

    // Weather.getSunrise and getSunset arrived in Connect IQ 3.3. Watches that
    // top out at 3.2 cannot even compile a call to them, so monkey.jungle
    // builds those with the empty variant below instead.
    (:sunTimes)
    private function querySunTimes(location as Position.Location) as Void {
        if (!(Weather has :getSunrise)) {
            return; // older firmware on a watch that otherwise supports it
        }
        var now = Time.now();
        var rise = Weather.getSunrise(location, now);
        var set = Weather.getSunset(location, now);
        if (rise != null && set != null) {
            var riseMinutes = minutesOfDay(rise);
            var setMinutes = minutesOfDay(set);
            if (setMinutes > riseMinutes) {
                _sunrise = riseMinutes;
                _sunset = setMinutes;
            }
        }
    }

    (:noSunTimes)
    private function querySunTimes(location as Position.Location) as Void {
    }

    private function minutesOfDay(moment as Time.Moment) as Number {
        var info = Gregorian.info(moment, Time.FORMAT_SHORT);
        return info.hour * 60 + info.min;
    }

    // Time of the next sunset (during the day) or sunrise (at night)
    private function nextSunEvent(nowMinutes as Number, is24Hour as Boolean) as String {
        if (_sunrise < 0) {
            return HorizonFields.NO_VALUE;
        }
        var event = (nowMinutes >= _sunrise && nowMinutes < _sunset) ? _sunset : _sunrise;
        var hour = event / 60;
        if (!is24Hour) {
            hour = hour % 12;
            if (hour == 0) {
                hour = 12;
            }
        }
        return hour.format("%02d") + ":" + (event % 60).format("%02d");
    }

    // The sun's height through the day as a curve over a horizon line. The
    // part above the horizon (daylight) is in the accent colour and a dot
    // marks the current time. The x axis runs from midnight to midnight.
    private function drawSunGraph(dc as Dc, w as Number, originY as Number, nowMinutes as Number) as Void {
        var left = w * 27 / 100;
        var width = w * 46 / 100;
        var top = originY + w * 645 / 1000;
        var height = w * 13 / 100;

        var known = _sunrise >= 0;
        var rise = known ? _sunrise : 360;
        var set = known ? _sunset : 1080;
        var dayLength = set - rise;
        if (dayLength < 60) {
            dayLength = 60;
        } else if (dayLength > 1380) {
            dayLength = 1380;
        }
        var noon = (rise + set) / 2.0;

        // height(t) = cos(angle from solar noon) - offset, which is zero at
        // sunrise and sunset. Scale it so both the peak and the trough fit.
        var offset = Math.cos(Math.PI * dayLength / MINUTES_PER_DAY).toFloat();
        var above = height * 62 / 100;
        var below = height - above;
        var scaleUp = above / (1.0 - offset);
        var scaleDown = below / (1.0 + offset);
        var scale = scaleUp < scaleDown ? scaleUp : scaleDown;
        var horizon = top + above;

        // dotted band under the horizon for the daylight hours
        var step = w / 40 > 4 ? w / 40 : 4;
        var dot = w / 220 + 1;
        var dayLeft = left + width * rise / MINUTES_PER_DAY;
        var dayRight = left + width * set / MINUTES_PER_DAY;
        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        for (var row = 1; row <= 2; row++) {
            for (var x = dayLeft + step / 2; x < dayRight; x += step) {
                dc.fillRectangle(x, horizon + row * below / 3, dot, dot);
            }
        }
        dc.setPenWidth(1);
        dc.drawLine(left, horizon, left + width, horizon);

        // the curve, in short straight segments
        var segments = 32;
        var pen = w / 130 > 2 ? w / 130 : 2;
        dc.setPenWidth(pen);
        var previousX = left;
        var previousH = sunHeight(0, noon, offset);
        for (var i = 1; i <= segments; i++) {
            var x = left + width * i / segments;
            var h = sunHeight(MINUTES_PER_DAY * i / segments, noon, offset);
            dc.setColor((known && previousH + h > 0) ? _accent : DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(previousX, horizon - previousH * scale, x, horizon - h * scale);
            previousX = x;
            previousH = h;
        }
        dc.setPenWidth(1);

        // current time
        var dotX = left + width * nowMinutes / MINUTES_PER_DAY;
        var dotY = horizon - sunHeight(nowMinutes, noon, offset) * scale;
        var radius = w / 70 > 3 ? w / 70 : 3;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dotX, dotY, radius + 2);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(dotX, dotY, radius);
    }

    private function sunHeight(minutes as Number, noon as Float, offset as Float) as Float {
        return (Math.cos((minutes - noon) * 2 * Math.PI / MINUTES_PER_DAY) - offset).toFloat();
    }
}
