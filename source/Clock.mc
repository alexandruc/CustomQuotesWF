using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;

class Clock extends WatchUi.Drawable {

    static var showSeconds = true;
    static var leadingZero = true;

    function initialize(params) {
        Drawable.initialize(params);
    }

    function draw(dc) {
        var width = dc.getWidth();
        var height = dc.getHeight();

        var clockTime = System.getClockTime();
        var hour = clockTime.hour;
        if (!System.getDeviceSettings().is24Hour) {
            if (hour > 12) {
                hour -= 12;
            } else if (hour == 0) {
                hour = 12;
            }
        }

        var hourStr;
        if (leadingZero) {
            hourStr = hour.format("%02d");
        } else {
            hourStr = hour.format("%d");
        }
        var timeStr = hourStr + ":" + clockTime.min.format("%02d");

        var font = gFontClock;
        var centerY = (height * 0.30).toNumber();

        dc.setColor(gClockColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            width / 2,
            centerY,
            font,
            timeStr,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        if (showSeconds) {
            var timeWidth = dc.getTextWidthInPixels(timeStr, font);
            var secStr = clockTime.sec.format("%02d");
            dc.setColor(gClockColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                width / 2 + timeWidth / 2 + 4,
                centerY,
                gFontSeconds,
                secStr,
                Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }
}
