using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Lang;
using Toybox.Math;

class BatteryMeter extends WatchUi.Drawable {

    static var showPercent = true;

    function initialize(params) {
        Drawable.initialize(params);
    }

    function draw(dc) {
        var width = dc.getWidth();
        var height = dc.getHeight();

        var level = System.getSystemStats().battery.toNumber();

        // Size the icon so the percentage text fits inside it.
        var label = level.format("%d") + "%";
        var probe = dc.getTextDimensions(label, Graphics.FONT_XTINY) as Lang.Array<Lang.Number>;
        var padX = (width * 0.012).toNumber();
        var padY = (height * 0.012).toNumber();
        var h = probe[1] + padY * 2;
        var w = probe[0] + padX * 2 + 6;   // text padding + border + nub
        // Centered horizontally at the top, with a proportional margin
        // (at least 1px) from the screen edges.
        var m = (width * 0.03).toNumber();
        if (m < 1) {
            m = 1;
        }
        var y = m;
        var x = width / 2 - w / 2;
        if (x < m) {
            x = m;
        }

        var color = gTheme.batteryOk;
        if (level <= 25) {
            color = gTheme.batteryLow;
        }
        if (level <= 10) {
            color = gTheme.batteryCritical;
        }

        var bodyW = w - 3;   // 3px nub on the right

        // Outline + nub
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(x, y, bodyW, h, 2);
        dc.fillRoundedRectangle(x + bodyW, y + h / 4, 3, h / 2, 1);

        // Track (full interior), then the level fill on top
        var innerX = x + 2;
        var innerY = y + 2;
        var innerW = bodyW - 4;
        var innerH = h - 4;
        dc.setColor(gTheme.trackLine, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(innerX, innerY, innerW, innerH);
        var fillW = (level * innerW / 100.0).toNumber();
        if (fillW > 0) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(innerX, innerY, fillW, innerH);
        }

        // Percentage drawn inside the icon (contrasting text color)
        if (showPercent) {
            dc.setColor(gTheme.batteryText, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                x + bodyW / 2,
                y + h / 2,
                Graphics.FONT_XTINY,
                label,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }
}
