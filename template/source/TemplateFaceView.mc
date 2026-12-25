import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Starter face: time in the centre, date above, steps and battery below.
// Positions are fractions of the screen size, so it adapts to any round or
// square watch. Replace the drawing code with your own design.
class TemplateFaceView extends WatchUi.WatchFace {

    private const DIM = 0x8A8A8A;
    private const AOD_DIM = 0x606060;

    private var _sleeping as Boolean = false;

    function initialize() {
        WatchFace.initialize();
    }

    // Load fonts and bitmaps here, never in onUpdate.
    function onLayout(dc as Dc) as Void {
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;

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

        // Always-on view for AMOLED watches: time only, dim, thin, and moved
        // every minute. Keep lit pixels under 10% of the screen.
        if (_sleeping && FaceKit.AlwaysOn.isRequired()) {
            var shift = FaceKit.AlwaysOn.shift(clock.min);
            dc.setColor(AOD_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx + shift[0], h / 2 + shift[1], Graphics.FONT_NUMBER_MILD, time,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var date = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 28 / 100, Graphics.FONT_SMALL,
            Lang.format("$1$ $2$ $3$", [date.day_of_week, date.day, date.month]),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h / 2, Graphics.FONT_NUMBER_HOT, time,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, h * 72 / 100, Graphics.FONT_SMALL,
            FaceKit.Data.steps() + " steps   " + FaceKit.Data.battery() + "%",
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
