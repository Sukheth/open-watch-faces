import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Weather;

// Icons drawn from shapes, so they scale with the screen and need no bitmaps.
module HorizonIcons {

    const RAIN_BLUE = 0x40A0FF;

    // Small icon for a field slot, centred on (x, y) and about 2*s wide and tall.
    // The caller sets the colour first.
    function drawField(dc as Dc, field as Number, x as Number, y as Number, s as Number) as Void {
        var pen = s / 4 > 1 ? s / 4 : 1;
        dc.setPenWidth(pen);
        if (field == HorizonFields.FIELD_TEMPERATURE || field == HorizonFields.FIELD_FEELS_LIKE) {
            // thermometer
            dc.drawLine(x, y - s, x, y + s / 3);
            dc.fillCircle(x, y + s / 2, s / 2);
        } else if (field == HorizonFields.FIELD_WIND) {
            dc.drawLine(x - s, y - s / 2, x + s / 2, y - s / 2);
            dc.drawLine(x - s, y, x + s, y);
            dc.drawLine(x - s, y + s / 2, x + s / 4, y + s / 2);
        } else if (field == HorizonFields.FIELD_SUN_EVENT) {
            // sun on the horizon
            var base = y + s / 2;
            dc.fillCircle(x, base, s * 6 / 10);
            dc.drawLine(x, y - s, x, y - s * 6 / 10);
            dc.drawLine(x - s, y - s / 3, x - s * 7 / 10, y - s / 10);
            dc.drawLine(x + s, y - s / 3, x + s * 7 / 10, y - s / 10);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - s, base + 1, 2 * s + 1, s);
        } else if (field == HorizonFields.FIELD_HEART_RATE) {
            dc.fillCircle(x - s / 2, y - s / 3, s / 2);
            dc.fillCircle(x + s / 2, y - s / 3, s / 2);
            dc.fillPolygon([[x - s, y - s / 6], [x + s, y - s / 6], [x, y + s]]);
        } else if (field == HorizonFields.FIELD_STEPS) {
            dc.fillEllipse(x - s / 2, y + s / 4, s / 3, s * 2 / 3);
            dc.fillEllipse(x + s / 2, y - s / 4, s / 3, s * 2 / 3);
        } else if (field == HorizonFields.FIELD_CALORIES) {
            // flame
            dc.fillPolygon([[x, y - s], [x + s * 2 / 3, y + s / 6], [x + s / 2, y + s],
                [x - s / 2, y + s], [x - s * 2 / 3, y + s / 6], [x - s / 4, y - s / 3]]);
        } else if (field == HorizonFields.FIELD_BATTERY) {
            dc.setPenWidth(1);
            dc.drawRectangle(x - s, y - s / 2, 2 * s - 1, s + 1);
            dc.fillRectangle(x + s - 1, y - s / 4, 2, s / 2 + 1);
            dc.fillRectangle(x - s + 2, y - s / 2 + 2, s, s - 3);
        } else if (field == HorizonFields.FIELD_HUMIDITY) {
            // drop
            dc.fillCircle(x, y + s / 3, s * 6 / 10);
            dc.fillPolygon([[x - s * 55 / 100, y + s / 6], [x + s * 55 / 100, y + s / 6], [x, y - s]]);
        } else if (field == HorizonFields.FIELD_RAIN_CHANCE) {
            for (var i = -1; i <= 1; i++) {
                var rx = x + i * s * 2 / 3;
                dc.drawLine(rx + s / 4, y - s * 2 / 3, rx - s / 4, y + s * 2 / 3);
            }
        } else if (field == HorizonFields.FIELD_FLOORS) {
            // stairs
            dc.drawLine(x - s, y + s, x - s, y + s / 3);
            dc.drawLine(x - s, y + s / 3, x - s / 3, y + s / 3);
            dc.drawLine(x - s / 3, y + s / 3, x - s / 3, y - s / 3);
            dc.drawLine(x - s / 3, y - s / 3, x + s / 3, y - s / 3);
            dc.drawLine(x + s / 3, y - s / 3, x + s / 3, y - s);
            dc.drawLine(x + s / 3, y - s, x + s, y - s);
        } else if (field == HorizonFields.FIELD_DISTANCE) {
            // double-headed arrow
            dc.drawLine(x - s / 2, y, x + s / 2, y);
            dc.fillPolygon([[x - s, y], [x - s / 3, y - s / 2], [x - s / 3, y + s / 2]]);
            dc.fillPolygon([[x + s, y], [x + s / 3, y - s / 2], [x + s / 3, y + s / 2]]);
        } else if (field == HorizonFields.FIELD_ALTITUDE) {
            // two peaks
            dc.fillPolygon([[x - s, y + s * 2 / 3], [x - s / 3, y - s * 2 / 3], [x + s / 3, y + s * 2 / 3]]);
            dc.fillPolygon([[x - s / 6, y + s * 2 / 3], [x + s / 2, y - s / 4], [x + s, y + s * 2 / 3]]);
        }
        dc.setPenWidth(1);
    }

    // Weather icon centred on (x, y) with radius r. Clouds are white, the sun
    // and lightning use the accent colour, rain is blue.
    function drawWeather(dc as Dc, condition as Number?, x as Number, y as Number, r as Number, accent as Number) as Void {
        var pen = r / 6 > 1 ? r / 6 : 1;
        dc.setPenWidth(pen);
        if (condition == null) {
            // no weather data yet: a dim ring
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(x, y, r / 2);
        } else if (condition == Weather.CONDITION_CLEAR || condition == Weather.CONDITION_MOSTLY_CLEAR
                || condition == Weather.CONDITION_FAIR) {
            drawSun(dc, x, y, r, accent);
        } else if (condition == Weather.CONDITION_PARTLY_CLOUDY || condition == Weather.CONDITION_PARTLY_CLEAR
                || condition == Weather.CONDITION_THIN_CLOUDS || condition == Weather.CONDITION_HAZY
                || condition == Weather.CONDITION_HAZE) {
            drawSun(dc, x - r / 3, y - r / 3, r * 2 / 3, accent);
            drawCloud(dc, x + r / 6, y + r / 5, r * 3 / 2);
        } else if (condition == Weather.CONDITION_MOSTLY_CLOUDY || condition == Weather.CONDITION_CLOUDY
                || condition == Weather.CONDITION_WINDY || condition == Weather.CONDITION_UNKNOWN) {
            drawCloud(dc, x, y, r * 2);
        } else if (condition == Weather.CONDITION_FOG || condition == Weather.CONDITION_MIST
                || condition == Weather.CONDITION_DUST || condition == Weather.CONDITION_SMOKE
                || condition == Weather.CONDITION_SAND || condition == Weather.CONDITION_SANDSTORM
                || condition == Weather.CONDITION_VOLCANIC_ASH) {
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(x - r, y - r / 2, x + r, y - r / 2);
            dc.drawLine(x - r * 2 / 3, y, x + r * 2 / 3, y);
            dc.drawLine(x - r, y + r / 2, x + r, y + r / 2);
        } else if (condition == Weather.CONDITION_THUNDERSTORMS || condition == Weather.CONDITION_SCATTERED_THUNDERSTORMS
                || condition == Weather.CONDITION_CHANCE_OF_THUNDERSTORMS || condition == Weather.CONDITION_TORNADO
                || condition == Weather.CONDITION_HURRICANE || condition == Weather.CONDITION_TROPICAL_STORM
                || condition == Weather.CONDITION_SQUALL) {
            drawCloud(dc, x, y - r / 4, r * 2);
            dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[x + r / 6, y + r / 6], [x - r / 3, y + r * 2 / 3], [x, y + r * 2 / 3],
                [x - r / 6, y + r * 6 / 5], [x + r / 3, y + r / 2], [x, y + r / 2]]);
        } else if (condition == Weather.CONDITION_SNOW || condition == Weather.CONDITION_LIGHT_SNOW
                || condition == Weather.CONDITION_HEAVY_SNOW || condition == Weather.CONDITION_FLURRIES
                || condition == Weather.CONDITION_CHANCE_OF_SNOW || condition == Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW
                || condition == Weather.CONDITION_ICE_SNOW || condition == Weather.CONDITION_ICE
                || condition == Weather.CONDITION_HAIL) {
            drawCloud(dc, x, y - r / 4, r * 2);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            for (var i = -1; i <= 1; i++) {
                dc.fillCircle(x + i * r / 2, y + r * 4 / 5, pen);
            }
        } else {
            // every remaining condition is some form of rain
            drawCloud(dc, x, y - r / 4, r * 2);
            dc.setColor(RAIN_BLUE, Graphics.COLOR_TRANSPARENT);
            for (var i = -1; i <= 1; i++) {
                var rx = x + i * r / 2;
                dc.drawLine(rx + r / 8, y + r / 2, rx - r / 8, y + r);
            }
        }
        dc.setPenWidth(1);
    }

    function drawSun(dc as Dc, x as Number, y as Number, r as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r / 2);
        // eight rays; direction vectors are in tenths
        var rays = [[10, 0], [7, 7], [0, 10], [-7, 7], [-10, 0], [-7, -7], [0, -10], [7, -7]];
        for (var i = 0; i < rays.size(); i++) {
            var dx = rays[i][0];
            var dy = rays[i][1];
            dc.drawLine(x + dx * r * 7 / 100, y + dy * r * 7 / 100, x + dx * r / 10, y + dy * r / 10);
        }
    }

    // White cloud centred on (x, y), w wide
    function drawCloud(dc as Dc, x as Number, y as Number, w as Number) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - w / 4, y + w / 10, w / 5);
        dc.fillCircle(x + w / 4, y + w / 10, w / 5);
        dc.fillCircle(x, y - w / 12, w * 3 / 10);
        dc.fillRectangle(x - w / 4, y + w / 10, w / 2, w / 5 + 1);
    }
}
