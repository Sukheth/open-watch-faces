import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.System;

//! Shared helpers for the watch faces in this repository.
//! Faces opt in per sub-module through their jungle file:
//!     base.FaceKit.annotations = Data;AlwaysOn
module FaceKit {

    //! Readings formatted for display. Every function returns NO_VALUE
    //! when the watch has no data, so faces never have to handle null.
    //! None of these need a manifest permission.
    (:Data)
    module Data {

        const NO_VALUE = "--";

        //! Live heart rate, falling back to the most recent history sample.
        function heartRate() as String {
            var info = Activity.getActivityInfo();
            var hr = info != null ? info.currentHeartRate : null;
            if (hr == null) {
                var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
                if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                    hr = sample.heartRate;
                }
            }
            return hr != null ? hr.toString() : NO_VALUE;
        }

        function steps() as String {
            var steps = ActivityMonitor.getInfo().steps;
            return steps != null ? steps.toString() : NO_VALUE;
        }

        function calories() as String {
            var calories = ActivityMonitor.getInfo().calories;
            return calories != null ? calories.toString() : NO_VALUE;
        }

        //! Battery percentage as a whole number, without the % sign.
        function battery() as String {
            return System.getSystemStats().battery.toNumber().toString();
        }
    }

    //! Helpers for the always-on (low power) view on AMOLED watches.
    //! Garmin's rules: light less than 10% of the screen and do not leave
    //! the same pixels lit, or the system blanks the display.
    (:AlwaysOn)
    module AlwaysOn {

        //! Largest shift, in pixels, in any direction.
        const MAX_SHIFT = 4;

        //! Offset [dx, dy] to add to everything drawn in always-on mode.
        //! It changes every minute: dx steps through -4, 0, 4 and dy flips
        //! between -4 and 4, so strokes up to 4 px thick never light the
        //! same pixels two minutes in a row.
        function shift(minute as Number) as [Number, Number] {
            var dx = ((minute % 3) - 1) * MAX_SHIFT;
            var dy = (minute % 2 == 0) ? -MAX_SHIFT : MAX_SHIFT;
            return [dx, dy];
        }

        //! True on watches that enforce burn-in protection (AMOLED).
        function isRequired() as Boolean {
            var settings = System.getDeviceSettings();
            if (settings has :requiresBurnInProtection) {
                return settings.requiresBurnInProtection;
            }
            return false;
        }
    }
}
