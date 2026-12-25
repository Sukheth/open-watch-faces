import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Weather;

// The data a field slot can show. The numbers are stored in settings, so
// only ever add new fields at the end (before FIELD_COUNT), and keep the
// Field strings and settings.xml in the same order.
module HorizonFields {

    const FIELD_NONE = 0;
    const FIELD_TEMPERATURE = 1;
    const FIELD_WIND = 2;
    const FIELD_SUN_EVENT = 3;
    const FIELD_HEART_RATE = 4;
    const FIELD_STEPS = 5;
    const FIELD_CALORIES = 6;
    const FIELD_BATTERY = 7;
    const FIELD_HUMIDITY = 8;
    const FIELD_RAIN_CHANCE = 9;
    const FIELD_FEELS_LIKE = 10;
    const FIELD_FLOORS = 11;
    const FIELD_DISTANCE = 12;
    const FIELD_ALTITUDE = 13;
    const FIELD_COUNT = 14;

    const NO_VALUE = "--";

    // Text for a field. Only uses characters in the Small font:
    // digits, A-Z, space and : / - % . °
    function value(field as Number, weather as Weather.CurrentConditions?, sunEvent as String) as String {
        if (field == FIELD_TEMPERATURE) {
            return temperature(weather != null ? weather.temperature : null);
        } else if (field == FIELD_FEELS_LIKE) {
            return temperature(weather != null ? weather.feelsLikeTemperature : null);
        } else if (field == FIELD_WIND) {
            return wind(weather);
        } else if (field == FIELD_SUN_EVENT) {
            return sunEvent;
        } else if (field == FIELD_HEART_RATE) {
            return FaceKit.Data.heartRate();
        } else if (field == FIELD_STEPS) {
            return FaceKit.Data.steps();
        } else if (field == FIELD_CALORIES) {
            return FaceKit.Data.calories();
        } else if (field == FIELD_BATTERY) {
            return FaceKit.Data.battery() + "%";
        } else if (field == FIELD_HUMIDITY) {
            return percent(weather != null ? weather.relativeHumidity : null);
        } else if (field == FIELD_RAIN_CHANCE) {
            return percent(weather != null ? weather.precipitationChance : null);
        } else if (field == FIELD_FLOORS) {
            return floors();
        } else if (field == FIELD_DISTANCE) {
            return distance();
        } else if (field == FIELD_ALTITUDE) {
            return altitude();
        }
        return "";
    }

    // Weather temperatures arrive in Celsius
    function temperature(celsius as Numeric?) as String {
        if (celsius == null) {
            return NO_VALUE;
        }
        var degrees = celsius.toFloat();
        if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
            degrees = degrees * 9 / 5 + 32;
        }
        return Math.round(degrees).toNumber().toString() + "°";
    }

    // Speed in km/h or mph plus compass direction, e.g. "12 NE"
    function wind(weather as Weather.CurrentConditions?) as String {
        var speed = weather != null ? weather.windSpeed : null;
        if (weather == null || speed == null) {
            return NO_VALUE;
        }
        var factor = System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE ? 2.237 : 3.6;
        var text = Math.round(speed * factor).toNumber().toString();
        var bearing = weather.windBearing;
        if (bearing != null) {
            var cardinals = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
            text += " " + cardinals[((bearing + 22) / 45) % 8];
        }
        return text;
    }

    function percent(amount as Number?) as String {
        return amount != null ? amount.toString() + "%" : NO_VALUE;
    }

    function floors() as String {
        var info = ActivityMonitor.getInfo();
        if (info has :floorsClimbed) {
            var climbed = info.floorsClimbed;
            if (climbed != null) {
                return climbed.toString();
            }
        }
        return NO_VALUE;
    }

    // Today's distance, stored by the watch in centimetres
    function distance() as String {
        var centimetres = ActivityMonitor.getInfo().distance;
        if (centimetres == null) {
            return NO_VALUE;
        }
        if (System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE) {
            return (centimetres / 160934.4).format("%.1f") + " MI";
        }
        return (centimetres / 100000.0).format("%.1f") + " KM";
    }

    function altitude() as String {
        var info = Activity.getActivityInfo();
        var metres = info != null ? info.altitude : null;
        if (metres == null) {
            return NO_VALUE;
        }
        if (System.getDeviceSettings().elevationUnits == System.UNIT_STATUTE) {
            return Math.round(metres * 3.28084).toNumber().toString() + " FT";
        }
        return Math.round(metres).toNumber().toString() + " M";
    }
}
