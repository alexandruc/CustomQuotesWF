using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Lang;
using Toybox.Application;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.ActivityMonitor as Mon;
using Toybox.Weather;
using Toybox.Position;

class CustomQuotesWFView extends WatchUi.WatchFace {

    hidden var width;
    hidden var height;

    hidden var dateLabel;
    hidden var stepsLabel;
    hidden var sunLabel;
    hidden var weatherLabel;

    hidden var showSeconds;
    hidden var leadingZero;
    hidden var dateFormat;
    hidden var distanceUnit;
    hidden var showBatteryPercent;

    hidden var typefaceFaces = null; // face-name fallback list for the vector typeface, null = system fonts
    hidden var quotePx = 0; // current vector quote size in px (0 = system enum font)

    // Acceptable face names per FontType option (index 0 = system bitmap fonts).
    // getVectorFont tries them in order, so other devices' faces can be appended.
    hidden const TYPE_FACES = [
        null,
        ["RobotoRegular", "Roboto"],
        ["RobotoCondensedRegular", "RobotoCondensed", "RobotoRegular"],
        ["RobotoCondensedBold", "RobotoBold", "RobotoRegular"],
        ["RobotoItalic", "RobotoRegular"],
    ];

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc) {
        setLayout(Rez.Layouts.WatchFace(dc));
        width = dc.getWidth();
        height = dc.getHeight();

        dateLabel = View.findDrawableById("DateLabel");
        stepsLabel = View.findDrawableById("StepsLabel");
        sunLabel = View.findDrawableById("SunLabel");
        weatherLabel = View.findDrawableById("WeatherLabel");

        applyFonts();
    }

    function onShow() {
        reloadSettings();
        applyFonts();
    }

    function onEnterSleep() {
        Application.getApp().setSleep(true);
        WatchUi.requestUpdate();
    }

    function onExitSleep() {
        Application.getApp().setSleep(false);
        WatchUi.requestUpdate();
    }

    function reloadSettings() {
        var app = Application.getApp();
        showSeconds = Props.getBool("ShowSeconds", true);
        leadingZero = Props.getBool("LeadingZero", true);
        dateFormat = Props.getNumber("DateFormat", 0);
        distanceUnit = Props.getNumber("DistanceUnit", 0);
        showBatteryPercent = Props.getBool("BatteryPercent", true);

        Clock.showSeconds = showSeconds;
        Clock.leadingZero = leadingZero;
        BatteryMeter.showPercent = showBatteryPercent;
        applyClockColor(app);
        applyFonts();
    }

    // Clock/date color only; quote and metric texts keep their theme colors.
    // 0 = theme accent, 1 = white, 2 = cyan, 3 = amber.
    hidden function applyClockColor(app) {
        var cc = app.overrideNumber("ClockColor", Props.getNumber("ClockColor", 0));
        switch (cc) {
            case 1: gClockColor = 0xFFFFFF; break;
            case 2: gClockColor = 0x00FFFF; break;
            case 3: gClockColor = 0xFFAA00; break;
            default: gClockColor = gTheme.time; break;
        }
    }

    // Applies the FontStyle size preset (system bitmap fonts), then, when a
    // vector FontType is selected, overrides all font globals with that face at
    // pixel sizes proportional to the screen height. If the device has none of
    // the faces (or no vector font support), the system preset stays in effect.
    hidden function applyFonts() {
        var fs = Props.getNumber("FontStyle", 0);
        applySystemPreset(fs);

        typefaceFaces = null;
        var ft = Application.getApp().overrideNumber("FontType", Props.getNumber("FontType", 0));
        // height is not set until onLayout(); this method also runs from
        // getInitialView via onSettingsChanged, so guard the layout-dependent
        // vector-font path (it is applied again from onLayout/onShow).
        if (ft > 0 && ft < TYPE_FACES.size() && height != null && height > 0) {
            typefaceFaces = TYPE_FACES[ft];
            var clockFont = typefaceAt((height * 0.24).toNumber());
            if (clockFont != null) {
                gFontClock = clockFont;
                gFontSeconds = typefaceAt((height * 0.05).toNumber());
                gFontDate = typefaceAt((height * 0.045).toNumber());
                quotePx = (height * 0.05).toNumber();
                gFontQuote = typefaceAt(quotePx);
                gFontValue = typefaceAt((height * 0.042).toNumber());
            } else {
                typefaceFaces = null;
                applySystemPreset(fs);
            }
        }
    }

    hidden function applySystemPreset(fs) {
        switch (fs) {
            case 1: // Large text
                gFontClock = Graphics.FONT_NUMBER_HOT;
                gFontDate = Graphics.FONT_SMALL;
                gFontQuote = Graphics.FONT_SMALL;
                gFontValue = Graphics.FONT_TINY;
                break;
            case 2: // Compact
                gFontClock = Graphics.FONT_NUMBER_MEDIUM;
                gFontDate = Graphics.FONT_XTINY;
                gFontQuote = Graphics.FONT_XTINY;
                gFontValue = Graphics.FONT_XTINY;
                break;
            case 3: // Mild numbers
                gFontClock = Graphics.FONT_NUMBER_MILD;
                gFontDate = Graphics.FONT_TINY;
                gFontQuote = Graphics.FONT_TINY;
                gFontValue = Graphics.FONT_XTINY;
                break;
            case 0:
            default: // Default
                gFontClock = Graphics.FONT_NUMBER_HOT;
                gFontDate = Graphics.FONT_TINY;
                gFontQuote = Graphics.FONT_TINY;
                gFontValue = Graphics.FONT_XTINY;
                break;
        }
        // keep the seconds font in sync with the clock tier for system presets
        if (gFontClock == Graphics.FONT_NUMBER_HOT) {
            gFontSeconds = Graphics.FONT_SMALL;
        } else {
            gFontSeconds = Graphics.FONT_TINY;
        }
    }

    // A sized vector font for the selected face list, or null when the device
    // has none of the faces.
    hidden function typefaceAt(px) {
        if (typefaceFaces == null || px < 8) {
            return null;
        }
        try {
            return Graphics.getVectorFont({:face => typefaceFaces, :size => px});
        } catch (e) {
            return null;
        }
    }

    function onUpdate(dc) {
        var info = Mon.getInfo();

        updateDate();
        updateSteps(info, dc);
        updateSunEvent(dc);
        updateWeather(dc);

        View.onUpdate(dc);

        drawPhrase(dc);
    }


    hidden function updateDate() {
        var now = Time.now();
        var text;
        if (dateFormat == 1) {
            var si = Gregorian.info(now, Time.FORMAT_SHORT);
            text = Lang.format("$1$/$2$/$3$", [si.day, si.month, si.year]);
        } else {
            var gi = Gregorian.info(now, Time.FORMAT_LONG);
            switch (dateFormat) {
                case 2:
                    text = Lang.format("$1$ $2$ $3$", [gi.day_of_week, gi.day, gi.month]);
                    break;
                case 3:
                    text = Lang.format("$1$ $2$", [gi.day_of_week, gi.day]);
                    break;
                case 0:
                default:
                    text = Lang.format("$1$ $2$, $3$", [gi.month, gi.day, gi.year]);
                    break;
            }
        }
        dateLabel.setColor(gClockColor);
        dateLabel.setFont(gFontDate);
        dateLabel.setText(text);
    }

    // Max width of a value label: 27% of the screen (column width is 33.3%).
    // If the text is wider, drop to the smaller font, then truncate with an
    // ellipsis, so large values can never overlap a neighbor or leave the screen.
    hidden const COL_W_FRAC = 0.27;

    hidden function setFitLabel(label, text, dc) {
        var maxW = (width * COL_W_FRAC).toNumber();
        var font = gFontValue;
        var dims = dc.getTextDimensions(text, font) as Lang.Array<Lang.Number>;
        if (dims[0] > maxW) {
            if (typefaceFaces != null) {
                // vector typeface: step the pixel size down instead of switching fonts
                var smaller = typefaceAt((height * 0.036).toNumber());
                if (smaller != null) {
                    font = smaller;
                    dims = dc.getTextDimensions(text, font) as Lang.Array<Lang.Number>;
                }
            } else if (font != Graphics.FONT_XTINY) {
                font = Graphics.FONT_XTINY;
                dims = dc.getTextDimensions(text, font) as Lang.Array<Lang.Number>;
            }
        }
        while (text.length() > 1 && dims[0] > maxW) {
            text = text.substring(0, text.length() - 2) + "…";
            dims = dc.getTextDimensions(text, font) as Lang.Array<Lang.Number>;
        }
        label.setFont(font);
        label.setColor(gTheme.metricValue);
        label.setText(text);
    }

    hidden function updateSteps(info, dc) {
        var text = "--";
        if (distanceUnit == 0) {
            if (info has :steps && info.steps != null) {
                text = info.steps.format("%d");
            }
        } else if (info has :distance && info.distance != null) {
            var km = info.distance / 100000.0;
            if (distanceUnit == 2) {
                km = km * 0.621371;
            }
            text = km.format("%.1f");
        }
        setFitLabel(stepsLabel, text, dc);
    }

    // Sunrise/sunset event: shows the next one (sunrise or sunset) as an icon
    // (in MetricIcons) plus its time here, respecting the device 12/24h setting.
    hidden function updateSunEvent(dc) {
        var text = "--";
        if (gSunEventSecs > 0) {
            var t = new Time.Moment(gSunEventSecs);
            var gi = Gregorian.info(t, Time.FORMAT_MEDIUM);
            var h = gi.hour;
            var m = gi.min;
            if (System.getDeviceSettings().is24Hour) {
                text = Lang.format("$1$:$2$", [h.format("%d"), m.format("%02d")]);
            } else {
                var h12 = h % 12;
                if (h12 == 0) {
                    h12 = 12;
                }
                text = Lang.format("$1$:$2$$3$", [h12.format("%d"), m.format("%02d"), h < 12 ? "a" : "p"]);
            }
        }
        setFitLabel(sunLabel, text, dc);
    }

    hidden function updateWeather(dc) {
        var text = "--";
        gWeatherCondition = -1;
        gIsNight = false;
        gSunEventIsRise = true;
        gSunEventSecs = 0;
        if (Toybox has :Weather) {
            var cond = Weather.getCurrentConditions();
            if (cond != null && cond has :condition && cond.condition != null) {
                gWeatherCondition = cond.condition;
            }
            // Location for sun events: the weather report's own location first,
            // then the GPS position (Positioning permission) as fallback.
            var pos = null;
            if (cond != null && cond has :observationLocationPosition) {
                pos = cond.observationLocationPosition;
            }
            if (pos == null && Toybox has :Position) {
                var pi = Position.getInfo();
                if (pi != null && pi has :position) {
                    pos = pi.position;
                }
            }
            var now = Time.now();
            if (pos != null) {
                var sr = Weather.getSunrise(pos, now);
                var ss = Weather.getSunset(pos, now);
                if (sr != null && ss != null) {
                    var t = now.value();
                    gIsNight = t < sr.value() || t > ss.value();
                    if (t < sr.value()) {
                        gSunEventIsRise = true;
                        gSunEventSecs = sr.value();
                    } else if (t < ss.value()) {
                        gSunEventIsRise = false;
                        gSunEventSecs = ss.value();
                    } else {
                        // after sunset: the next event is tomorrow's sunrise
                        var tomorrow = now.add(new Time.Duration(24 * 3600));
                        var sr2 = Weather.getSunrise(pos, tomorrow);
                        if (sr2 != null) {
                            gSunEventIsRise = true;
                            gSunEventSecs = sr2.value();
                        }
                    }
                }
            }
            if (cond != null && cond has :temperature && cond.temperature != null) {
                var temp = cond.temperature.toFloat();
                var ds = System.getDeviceSettings();
                if (ds has :temperatureUnits && ds.temperatureUnits == System.UNIT_STATUTE) {
                    temp = temp * 1.8 + 32;
                }
                text = temp.format("%.0f") + "°";
            }
        }
        setFitLabel(weatherLabel, text, dc);
    }


    // Quote area: centered in the band below the date, above the icons. Short
    // quotes take one row, longer quotes wrap onto a second row. When even two
    // rows cannot hold the quote, the rows scroll vertically, advancing one
    // line every QUOTE_SCROLL_SECS seconds (wall-clock driven, no timer needed
    // since onUpdate fires about once per second while awake).
    hidden const QUOTE_W_FRAC = 0.80;
    hidden const DATE_Y_FRAC = 0.42; // keep in sync with layout.xml DateLabel y
    hidden const QUOTE_SCROLL_SECS = 2;

    hidden function drawPhrase(dc) {
        var phrase = gPhrases.getPhrase();
        if (phrase.length() == 0) {
            return;
        }
        var maxW = (width * QUOTE_W_FRAC).toNumber();
        var iconY = (height * 0.72).toNumber();
        var dateDims = dc.getTextDimensions("Ag", gFontDate) as Lang.Array<Lang.Number>;
        // The band the quote may occupy: below the date row, above the icons.
        var bandTop = (height * DATE_Y_FRAC).toNumber() + dateDims[1] + (height * 0.01).toNumber();
        var bandBot = iconY - (height * 0.03).toNumber();
        var avail = bandBot - bandTop;
        if (avail <= 0) {
            return;
        }

        // Largest font at which two rows still fit the band (so a 2-row quote
        // never overlaps the date or the icons).
        var font = gFontQuote;
        var px = quotePx;
        var lineH = (dc.getTextDimensions("Ag", font) as Lang.Array<Lang.Number>)[1];
        for (var attempt = 0; attempt < 4 && lineH * 2 > avail; attempt++) {
            var nf = null;
            if (typefaceFaces != null) {
                px -= 6;
                if (px < 10) {
                    px = 10;
                }
                nf = typefaceAt(px);
            } else {
                nf = shrinkSystemFont(font);
            }
            if (nf == null || nf == font) {
                break;
            }
            font = nf;
            lineH = (dc.getTextDimensions("Ag", font) as Lang.Array<Lang.Number>)[1];
        }

        var lines = wrapLines(phrase, font, maxW, dc) as Lang.Array<Lang.String>;
        var rows = (lineH * 2 <= avail) ? 2 : 1;

        var show = lines;
        if (lines.size() > rows) {
            // Vertical scroll: show `rows` lines at a time, advancing one line
            // every QUOTE_SCROLL_SECS seconds.
            var pages = lines.size() - rows + 1;
            var page = (Time.now().value() / QUOTE_SCROLL_SECS) % pages;
            show = [] as Lang.Array<Lang.String>;
            for (var k = page; k < page + rows && k < lines.size(); k++) {
                show.add(lines[k]);
            }
        }

        var blockH = show.size() * lineH;
        var y = bandTop + (avail - blockH) / 2;
        if (y < bandTop) {
            y = bandTop;
        }
        dc.setColor(gTheme.phrase, Graphics.COLOR_TRANSPARENT);
        for (var j = 0; j < show.size(); j++) {
            dc.drawText(width / 2, y, font, show[j], Graphics.TEXT_JUSTIFY_CENTER);
            y += lineH;
        }
    }

    hidden function shrinkSystemFont(f) {
        if (f == Graphics.FONT_SMALL) {
            return Graphics.FONT_TINY;
        }
        if (f == Graphics.FONT_TINY) {
            return Graphics.FONT_XTINY;
        }
        return null;
    }

    // Greedy word wrap into as many lines as needed; every line is kept within
    // maxW (a single word wider than the band is truncated with an ellipsis).
    hidden function wrapLines(text, font, maxW, dc) {
        var dims = dc.getTextDimensions(text, font) as Lang.Array<Lang.Number>;
        if (dims[0] <= maxW) {
            return [text];
        }
        var words = splitWords(text) as Lang.Array<Lang.String>;
        var lines = [] as Lang.Array<Lang.String>;
        var cur = "";
        for (var i = 0; i < words.size(); i++) {
            var cand = cur.length() == 0 ? words[i] : cur + " " + words[i];
            var d = dc.getTextDimensions(cand, font) as Lang.Array<Lang.Number>;
            if (d[0] > maxW && cur.length() > 0) {
                lines.add(cur);
                cur = words[i];
            } else {
                cur = cand;
            }
        }
        if (cur.length() > 0) {
            lines.add(cur);
        }
        for (var j = 0; j < lines.size(); j++) {
            var dd = dc.getTextDimensions(lines[j], font) as Lang.Array<Lang.Number>;
            if (dd[0] > maxW) {
                lines[j] = truncateTo(lines[j], font, maxW, dc);
            }
        }
        return lines;
    }

    hidden function splitWords(text) {
        var words = [] as Lang.Array<Lang.String>;
        var chars = text.toCharArray() as Lang.Array<Lang.Char>;
        var cur = "";
        for (var i = 0; i < chars.size(); i++) {
            var ch = chars[i];
            if (ch == ' ') {
                if (cur.length() > 0) {
                    words.add(cur);
                    cur = "";
                }
            } else {
                cur += ch.toString();
            }
        }
        if (cur.length() > 0) {
            words.add(cur);
        }
        return words;
    }

    hidden function truncateTo(text, font, maxW, dc) {
        var t = text;
        var dims = dc.getTextDimensions(t, font) as Lang.Array<Lang.Number>;
        while (t.length() > 1 && dims[0] > maxW) {
            t = t.substring(0, t.length() - 2) + "…";
            dims = dc.getTextDimensions(t, font) as Lang.Array<Lang.Number>;
        }
        return t;
    }
}
