import Toybox.Complications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;
import Toybox.WatchUi;

// Split digital face: hours left and minutes right of an orange centre line,
// training status and date above, four stats and battery below.
// Coordinates are absolute pixels for 454x454 round screens.
class MeridianView extends WatchUi.WatchFace {

    private const ORANGE = 0xFF7A00;
    private const GRAY = 0x8A8A8A;
    private const AOD_GRAY = 0x505050;

    // Seven-segment masks for 0-9 (bits: a=1 top, b=2 top-right, c=4 bottom-right,
    // d=8 bottom, e=16 bottom-left, f=32 top-left, g=64 middle)
    private const SEGMENTS = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111];

    // Always-on digits: thin strokes so shifting them every minute clears the old pixels
    private const AOD_DIGIT_W = 52;
    private const AOD_DIGIT_H = 100;
    private const AOD_STROKE = 4;

    // Icons sit in fixed outer columns; values hug the divider so both columns line up
    private const ICON_X = 140;
    private const VALUE_X = 22;

    private var _sleeping as Boolean = false;

    // Bitmap fonts from resources/fonts; system fonts are placeholders until onLayout
    private var _bigFont as FontType = Graphics.FONT_NUMBER_HOT;
    private var _medFont as FontType = Graphics.FONT_MEDIUM;
    private var _smallFont as FontType = Graphics.FONT_TINY;
    private var _tinyFont as FontType = Graphics.FONT_XTINY;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _bigFont = WatchUi.loadResource(Rez.Fonts.Big) as FontType;
        _medFont = WatchUi.loadResource(Rez.Fonts.Med) as FontType;
        _smallFont = WatchUi.loadResource(Rez.Fonts.Small) as FontType;
        _tinyFont = WatchUi.loadResource(Rez.Fonts.Tiny) as FontType;
    }

    function onUpdate(dc as Dc) as Void {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;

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

        if (_sleeping) {
            drawAlwaysOn(dc, cx, cy, hour, clock.min);
            return;
        }

        var now = Time.now();
        var shortInfo = Gregorian.info(now, Time.FORMAT_SHORT);
        var medInfo = Gregorian.info(now, Time.FORMAT_MEDIUM);

        // training status row (acute load itself isn't exposed to Connect IQ)
        drawCenteredStat(dc, cx, 78, :bolt, getTrainingStatus());

        // date row
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - VALUE_X, 130, _medFont, (medInfo.day_of_week as String).toUpper(),
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx + VALUE_X, 130, _medFont, shortInfo.month + "/" + shortInfo.day,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // big split time
        dc.drawText(cx - VALUE_X, 218, _bigFont, hour.format("%02d"),
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx + VALUE_X, 218, _bigFont, clock.min.format("%02d"),
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // orange divider
        dc.setColor(ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - 2, 108, 4, 260);

        // stats: left column value ends at the divider, right column starts at it
        drawLeftStat(dc, cx, 305, :heart, FaceKit.Data.heartRate());
        drawRightStat(dc, cx, 305, :flame, FaceKit.Data.calories());
        drawLeftStat(dc, cx, 352, :vo2, getVo2Max());
        drawRightStat(dc, cx, 352, :steps, FaceKit.Data.steps());

        // battery
        dc.setColor(GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 400, _smallFont, FaceKit.Data.battery(),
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

    // AMOLED always-on view: dim, thin seven-segment time only, moved a few
    // pixels every minute so no pixel stays lit (burn-in protection).
    private function drawAlwaysOn(dc as Dc, cx as Number, cy as Number, hour as Number, minute as Number) as Void {
        var shift = FaceKit.AlwaysOn.shift(minute);
        var x = cx + shift[0];
        var y = cy - AOD_DIGIT_H / 2 + shift[1];
        dc.setColor(AOD_GRAY, Graphics.COLOR_TRANSPARENT);
        drawNumber(dc, x - 18, y, hour, true);
        drawNumber(dc, x + 18, y, minute, false);
    }

    // Draws a two-digit number; alignRight puts its right edge at x, otherwise its left edge
    private function drawNumber(dc as Dc, x as Number, y as Number, value as Number, alignRight as Boolean) as Void {
        var w = AOD_DIGIT_W;
        var gap = AOD_STROKE * 2;
        var left = alignRight ? x - (w * 2 + gap) : x;
        drawDigit(dc, left, y, value / 10);
        drawDigit(dc, left + w + gap, y, value % 10);
    }

    private function drawDigit(dc as Dc, x as Number, y as Number, digit as Number) as Void {
        var w = AOD_DIGIT_W;
        var h = AOD_DIGIT_H;
        var t = AOD_STROKE;
        var mask = SEGMENTS[digit] as Number;
        var half = h / 2;
        if (mask & 1 != 0) { dc.fillRectangle(x, y, w, t); }
        if (mask & 2 != 0) { dc.fillRectangle(x + w - t, y, t, half + t / 2); }
        if (mask & 4 != 0) { dc.fillRectangle(x + w - t, y + half - t / 2, t, h - half + t / 2); }
        if (mask & 8 != 0) { dc.fillRectangle(x, y + h - t, w, t); }
        if (mask & 16 != 0) { dc.fillRectangle(x, y + half - t / 2, t, h - half + t / 2); }
        if (mask & 32 != 0) { dc.fillRectangle(x, y, t, half + t / 2); }
        if (mask & 64 != 0) { dc.fillRectangle(x, y + half - t / 2, w, t); }
    }

    // Icon + gray text, centred as a pair
    private function drawCenteredStat(dc as Dc, cx as Number, y as Number, icon as Symbol, text as String) as Void {
        var textW = dc.getTextWidthInPixels(text, _smallFont);
        var left = cx - (textW + 30) / 2;
        drawIcon(dc, left + 10, y, icon);
        dc.setColor(GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + 30, y, _smallFont, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawLeftStat(dc as Dc, cx as Number, y as Number, icon as Symbol, value as String) as Void {
        drawIcon(dc, cx - ICON_X, y, icon);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - VALUE_X, y, _medFont, value, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawRightStat(dc as Dc, cx as Number, y as Number, icon as Symbol, value as String) as Void {
        drawIcon(dc, cx + ICON_X, y, icon);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + VALUE_X, y, _medFont, value, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Small orange icons drawn from shapes
    private function drawIcon(dc as Dc, x as Number, y as Number, icon as Symbol) as Void {
        dc.setColor(ORANGE, Graphics.COLOR_TRANSPARENT);
        if (icon == :steps) {
            dc.fillEllipse(x - 5, y + 2, 4, 8);
            dc.fillEllipse(x + 5, y - 3, 4, 8);
        } else if (icon == :heart) {
            dc.fillCircle(x - 5, y - 3, 6);
            dc.fillCircle(x + 5, y - 3, 6);
            dc.fillPolygon([[x - 11, y - 1], [x + 11, y - 1], [x, y + 11]]);
        } else if (icon == :flame) {
            dc.fillPolygon([[x, y - 12], [x + 8, y], [x + 6, y + 8], [x - 6, y + 8], [x - 8, y], [x - 3, y - 4]]);
        } else if (icon == :vo2) {
            // orange "VO2" label as the VO2 max icon
            dc.drawText(x, y, _tinyFont, "VO2", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else if (icon == :bolt) {
            dc.fillPolygon([[x + 3, y - 12], [x - 7, y + 2], [x, y + 2], [x - 3, y + 12], [x + 7, y - 2], [x, y - 2]]);
        }
    }

    // Needs the ComplicationSubscriber permission
    private function getTrainingStatus() as String {
        try {
            var comp = Complications.getComplication(new Complications.Id(Complications.COMPLICATION_TYPE_TRAINING_STATUS));
            var value = comp.value;
            if (value != null) {
                return value.toString().toUpper();
            }
        } catch (e) {
        }
        return FaceKit.Data.NO_VALUE;
    }

    // Needs the UserProfile permission
    private function getVo2Max() as String {
        var vo2 = UserProfile.getProfile().vo2maxRunning;
        return vo2 != null ? vo2.toString() : FaceKit.Data.NO_VALUE;
    }

}
