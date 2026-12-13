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
using Toybox.Math;

// CustomQuotesWF: bold date and HH:MM over a three-group metrics row (weather,
// steps, battery meter) between two thin rules, then a large centered quote
// wrapped to the screen width. The original face's icons are reused for the
// row. Low power shows only the time (burn-in/battery).
class CustomQuotesWFView extends WatchUi.WatchFace {

    hidden var width = 0;
    hidden var height = 0;

    hidden var dateFormat = 2;
    hidden var distanceUnit = 0;
    hidden var leadingZero = true;

    hidden var typefaceFaces = null; // face-name fallback list, null = system fonts
    hidden var quotePx = 0;          // sized vector quote font in px (0 = system enum)
    hidden var fontGen = 0;          // invalidates the cached quote layout
    hidden var fittedGen = -1;       // fontGen the value font was last fitted to
    hidden var compactPreset = false; // FontStyle "Compact" pins the value font

    // The shoe is resident; one weather icon at a time is loaded on change
    // (heap-friendly on old devices).
    hidden var stepsRef = null;
    hidden var sunriseIcon = null;
    hidden var sunsetIcon = null;
    hidden var weatherRef = null;
    hidden var weatherKindCached = -1;
    // drawScaledBitmap is declared from API 4.0 but some devices (e.g. fr255s)
    // do not implement it: `dc has :drawScaledBitmap` is true there while the
    // call aborts the app. Probe once with a throwaway 2x2 draw and fall back
    // to the 16px icon set when it raises.
    hidden var iconScaleOk = false;

    hidden var quoteLines as Lang.Array<Lang.String>? = null;
    hidden var quoteKey = "";
    hidden var weatherSecs = 0;
    hidden var weatherCond = -1;
    hidden var weatherTemp = "--";
    hidden var sunSecs = 0;
    hidden var sunRiseSecs = 0;
    hidden var sunSetSecs = 0;
    hidden var sunIsRise = true;
    hidden var night = false;

    // Low-power cadence recovery (dropped onEnter/onExitSleep callbacks).
    hidden var lastFrame = 0;
    hidden var fastStart = 0;
    hidden var tentative = false;

    // Acceptable face names per FontType option (index 0 = system bitmap fonts).
    hidden const TYPE_FACES = [
        null,
        ["RobotoRegular", "Roboto"],
        ["RobotoCondensedRegular", "RobotoCondensed", "RobotoRegular"],
        ["RobotoCondensedBold", "RobotoBold", "RobotoRegular"],
        ["RobotoItalic", "RobotoRegular"],
    ];

    // Layout, as fractions of the screen size. The vertical stops move on
    // 240px MIP screens (set in onLayout): their system bitmap clock is short
    // but wide-font values need a taller band.
    hidden var dateY = 0.060;
    hidden var timeY = 0.215;
    hidden var rule1Y = 0.330;
    hidden var rule2Y = 0.525;
    // The icon+value pair is centered in the band in onLayout/after each
    // value-font fit; both are pixel centers.
    hidden var iconCY = 0;
    hidden var valueCY = 0;
    hidden const RULE_X0 = 0.09;
    hidden const RULE_X1 = 0.91;
    hidden const COL0 = 0.125;
    hidden const COL1 = 0.375;
    hidden const COL2 = 0.625;
    hidden const COL3 = 0.875;
    hidden const ICON_FRAC = 0.062;
    hidden const VALUE_FRAC = 0.091;
    hidden const QUOTE_FRAC = 0.088;
    hidden var quoteTop = 0.548;
    hidden var quoteBot = 0.93;
    hidden var quoteW = 0.88;
    hidden var quoteRows = 3;
    hidden const QUOTE_SCROLL_SECS = 4;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc) {
        setLayout(Rez.Layouts.WatchFace(dc));
        width = dc.getWidth();
        height = dc.getHeight();
        if (height < 300) {
            // Compact MIP: the round edge crops a date at 0.06 and the
            // 16px icons + bitmap values need a taller band.
            dateY = 0.085;
            timeY = 0.215;
            rule1Y = 0.305;
            rule2Y = 0.505;
            // Round 240px edge: a third row at FONT_SMALL would be clipped.
            quoteTop = 0.50;
            quoteBot = 0.88;
            quoteW = 0.78;
            quoteRows = 2;
        } else {
            dateY = 0.060;
            timeY = 0.215;
            rule1Y = 0.330;
            rule2Y = 0.525;
            quoteTop = 0.548;
            quoteBot = 0.93;
            quoteW = 0.88;
            quoteRows = 3;
        }
        applyFonts();
        iconScaleOk = probeIconScaling(dc);
        layoutMetrics(dc);
        loadAssets();
    }

    hidden function probeIconScaling(dc) {
        if (!(dc has :drawScaledBitmap)) {
            return false;
        }
        try {
            dc.drawScaledBitmap(0, 0, 2, 2, WatchUi.loadResource(Rez.Drawables.IconShoeSmall));
            return true;
        } catch (e) {
            return false;
        }
    }

    function onShow() {
        reloadSettings();
    }

    function onEnterSleep() {
        Application.getApp().setSleep(true);
        lastFrame = 0;
        fastStart = 0;
        tentative = false;
        WatchUi.requestUpdate();
    }

    function onExitSleep() {
        Application.getApp().setSleep(false);
        lastFrame = 0;
        fastStart = 0;
        tentative = false;
        WatchUi.requestUpdate();
    }

    function reloadSettings() {
        var app = Application.getApp();
        dateFormat = Props.getNumber("DateFormat", 2);
        distanceUnit = Props.getNumber("DistanceUnit", 0);
        leadingZero = Props.getBool("LeadingZero", true);
        applyClockColor(app);
        applyFonts();
        if (width > 0) {
            loadAssets();
        }
    }

    // Time/date color override; 0 = theme accent, 1 = white, 2 = cyan, 3 = amber.
    hidden function applyClockColor(app) {
        var cc = app.overrideNumber("ClockColor", Props.getNumber("ClockColor", 0));
        switch (cc) {
            case 1: gClockColor = 0xFFFFFF; break;
            case 2: gClockColor = 0x00FFFF; break;
            case 3: gClockColor = 0xFFAA00; break;
            default: gClockColor = gTheme.time; break;
        }
    }

    // FontStyle selects the clock size preset; FontType overrides every font
    // with a sized vector face when the device has one.
    hidden function applyFonts() {
        var fs = Props.getNumber("FontStyle", 0);
        applySystemPreset(fs);

        typefaceFaces = null;
        quotePx = 0;
        var ft = Application.getApp().overrideNumber("FontType", Props.getNumber("FontType", 3));
        // height is not set until onLayout(); this method also runs from
        // getInitialView via onSettingsChanged, so guard the layout-dependent
        // vector-font path (it is applied again from onLayout/onShow).
        if (ft > 0 && ft < TYPE_FACES.size() && height != null && height > 0) {
            typefaceFaces = TYPE_FACES[ft];
            var clockFont = typefaceAt((height * 0.27).toNumber());
            if (clockFont != null) {
                gFontClock = clockFont;
                gFontDate = typefaceAt((height * 0.070).toNumber());
                quotePx = (height * QUOTE_FRAC).toNumber();
                gFontQuote = typefaceAt(quotePx);
                gFontValue = typefaceAt((height * VALUE_FRAC).toNumber());
            } else {
                typefaceFaces = null;
                quotePx = 0;
                applySystemPreset(fs);
            }
        }
        fontGen++;
    }

    hidden function applySystemPreset(fs) {
        compactPreset = (fs == 2);
        switch (fs) {
            case 1: // Large text
                gFontClock = Graphics.FONT_NUMBER_HOT;
                break;
            case 2: // Compact
                gFontClock = Graphics.FONT_NUMBER_MEDIUM;
                gFontDate = Graphics.FONT_XTINY;
                gFontQuote = Graphics.FONT_XTINY;
                gFontValue = Graphics.FONT_XTINY;
                return;
            case 3: // Mild numbers
                gFontClock = Graphics.FONT_NUMBER_MILD;
                break;
            case 0:
            default:
                gFontClock = Graphics.FONT_NUMBER_HOT;
                break;
        }
        // FONT_NUMBER_HOT is oversized on 240px MIP screens (overlaps the
        // date); step down for compact displays.
        if (gFontClock == Graphics.FONT_NUMBER_HOT && height > 0 && height < 300) {
            gFontClock = Graphics.FONT_NUMBER_MEDIUM;
        }
        gFontDate = Graphics.FONT_TINY;
        gFontQuote = Graphics.FONT_SMALL;
        // Four two-line groups on a 240px MIP screen leave ~60px per column;
        // a five-digit step count in FONT_SMALL would cross into its
        // neighbours, so compact displays keep the value font one step down.
        // On full-size screens FONT_MEDIUM no longer fits four columns of
        // five-digit values, so FONT_SMALL stays the system-font ceiling.
        gFontValue = (height > 0 && height < 300) ? Graphics.FONT_TINY : Graphics.FONT_SMALL;
    }

    // Keeps "12345", "03:28" and "100%" inside their column on the metrics
    // row: vector faces step down in size, system faces step down to the
    // largest preset that fits. Skipped for the user-picked Compact style.
    hidden function fitValueFont(dc) {
        if (!compactPreset) {
            var limit = (width * 0.25).toNumber() - 8;
            var probe = ["12345", "03:28", "100%"];
            if (typefaceFaces != null) {
                var vp = (height * VALUE_FRAC).toNumber();
                var chosen = null;
                while (vp > 12) {
                    var f = typefaceAt(vp);
                    if (f == null) {
                        break;
                    }
                    chosen = f;
                    if (fitsProbe(dc, probe, f, limit)) {
                        break;
                    }
                    vp -= 2;
                }
                if (chosen != null) {
                    gFontValue = chosen;
                }
            } else {
                var presets = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
                var chosenFont = Graphics.FONT_XTINY;
                for (var i = 0; i < presets.size(); i++) {
                    if (fitsProbe(dc, probe, presets[i], limit)) {
                        chosenFont = presets[i];
                        break;
                    }
                }
                gFontValue = chosenFont;
            }
        }
        // The fitted value size changes the pair's height; re-center it.
        layoutMetrics(dc);
    }

    // Centers the icon+value pair between the rules: a fixed gap between the
    // two, equal margins above and below, so neither hugs a rule.
    hidden function layoutMetrics(dc) {
        var s = iconPx();
        var lh = (dc.getTextDimensions("Ag", gFontValue) as Lang.Array<Lang.Number>)[1];
        var bandTop = height * rule1Y;
        var bandBot = height * rule2Y;
        var gap = height * 0.007;
        var top = bandTop + (bandBot - bandTop - (s + gap + lh)) / 2;
        iconCY = (top + s / 2).toNumber();
        valueCY = (top + s + gap + lh / 2).toNumber();
    }

    // Row icon edge: scaled art where the device supports drawScaledBitmap,
    // the native 16px copies elsewhere. Keeps the icon+value pair centered.
    hidden function iconPx() {
        if (!iconScaleOk) {
            return 16;
        }
        var s = (height * ICON_FRAC).toNumber();
        return s < 10 ? 10 : s;
    }

    hidden function fitsProbe(dc, probe as Lang.Array<Lang.String>, font, limit) {
        for (var i = 0; i < probe.size(); i++) {
            var d = dc.getTextDimensions(probe[i], font) as Lang.Array<Lang.Number>;
            if (d[0] > limit) {
                return false;
            }
        }
        return true;
    }

    hidden function typefaceAt(px) {
        if (typefaceFaces == null || px < 8) {
            return null;
        }
        // getVectorFont is missing before API 4.0 (e.g. fr245); the symbol
        // lookup itself aborts the app, so it must be guarded, not try/caught.
        if (!(Toybox.Graphics has :getVectorFont)) {
            return null;
        }
        try {
            return Graphics.getVectorFont({:face => typefaceFaces, :size => px});
        } catch (e) {
            return null;
        }
    }

    // The three row icons are resident (one weather icon swaps on change).
    // Sized icons when scaled drawing works, the 16px set otherwise.
    hidden function loadAssets() {
        weatherRef = null;
        weatherKindCached = -1;
        if (iconScaleOk) {
            stepsRef = WatchUi.loadResource(Rez.Drawables.IconShoe);
            sunriseIcon = WatchUi.loadResource(Rez.Drawables.IconSunrise);
            sunsetIcon = WatchUi.loadResource(Rez.Drawables.IconSunset);
        } else {
            stepsRef = WatchUi.loadResource(Rez.Drawables.IconShoeSmall);
            sunriseIcon = WatchUi.loadResource(Rez.Drawables.IconSunriseSmall);
            sunsetIcon = WatchUi.loadResource(Rez.Drawables.IconSunsetSmall);
        }
    }

    function onUpdate(dc) {
        updateCadence();
        updateWeather();
        updateSun();

        View.onUpdate(dc);

        if (fittedGen != fontGen) {
            // The value size is capped once per font change: a typeface wide
            // enough to cross the 4-column pitch is stepped down to fit.
            fitValueFont(dc);
            fittedGen = fontGen;
        }

        var sleeping = Application.getApp().isSleeping();
        drawTime(dc);
        if (sleeping) {
            return;
        }
        drawDate(dc);
        drawRules(dc);
        drawMetrics(dc);
        drawQuote(dc);
    }

    // Recovers the power state from the update cadence when the sleep callbacks
    // are dropped. Low power: a ~1.5s burst once a minute. High power: ~1 Hz.
    hidden function updateCadence() {
        var now = Time.now().value();
        var app = Application.getApp();
        if (lastFrame == 0) {
            lastFrame = now;
            return;
        }
        var gap = now - lastFrame;
        if (app.isSleeping()) {
            if (gap >= 90) {
                // long silence then a frame: gesture wake with Always On off
                app.setSleep(false);
                tentative = true;
                fastStart = now;
            } else if (gap <= 5) {
                if (fastStart == 0) {
                    fastStart = now;
                }
                if (now - fastStart >= 5) {
                    // lasted well past a low-power burst: really awake
                    app.setSleep(false);
                    tentative = false;
                }
            } else {
                fastStart = 0;
            }
        } else if (tentative) {
            if (gap > 30) {
                // the stream died like a burst: that was not a real wake
                app.setSleep(true);
                tentative = false;
                fastStart = 0;
            } else if (now - fastStart >= 3) {
                tentative = false;
            }
        }
        lastFrame = now;
    }

    hidden function drawTime(dc) {
        var ct = System.getClockTime();
        var hour = ct.hour;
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
        dc.setColor(gClockColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            width / 2,
            (height * timeY).toNumber(),
            gFontClock,
            hourStr + ":" + ct.min.format("%02d"),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    hidden function drawDate(dc) {
        var now = Time.now();
        var text;
        if (dateFormat == 1) {
            var si = Gregorian.info(now, Time.FORMAT_SHORT);
            text = Lang.format("$1$/$2$/$3$", [si.day, si.month, si.year]);
        } else {
            var gi = Gregorian.info(now, Time.FORMAT_LONG);
            switch (dateFormat) {
                case 3:
                    text = Lang.format("$1$ $2$", [gi.day_of_week, gi.day]);
                    break;
                case 2:
                    text = Lang.format("$1$ $2$ $3$", [gi.day_of_week, gi.day, gi.month]);
                    break;
                case 0:
                default:
                    text = Lang.format("$1$ $2$, $3$", [gi.month, gi.day, gi.year]);
                    break;
            }
        }
        dc.setColor(gClockColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            width / 2,
            (height * dateY).toNumber(),
            gFontDate,
            text.toUpper(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    hidden function drawRules(dc) {
        dc.setColor(gTheme.metricLabel, Graphics.COLOR_TRANSPARENT);
        var x0 = (width * RULE_X0).toNumber();
        var x1 = (width * RULE_X1).toNumber();
        var y1 = (height * rule1Y).toNumber();
        var y2 = (height * rule2Y).toNumber();
        dc.drawLine(x0, y1, x1, y1);
        dc.drawLine(x0, y2, x1, y2);
    }

    hidden function updateWeather() {
        var now = Time.now().value();
        if (weatherSecs != 0 && now - weatherSecs < 60) {
            return;
        }
        weatherSecs = now;
        weatherCond = -1;
        weatherTemp = "--";
        if (Toybox has :Weather) {
            var cond = Weather.getCurrentConditions();
            if (cond != null && cond has :condition && cond.condition != null) {
                weatherCond = cond.condition;
            }
            if (cond != null && cond has :temperature && cond.temperature != null) {
                var temp = cond.temperature.toFloat();
                var ds = System.getDeviceSettings();
                if (ds has :temperatureUnits && ds.temperatureUnits == System.UNIT_STATUTE) {
                    temp = temp * 1.8 + 32;
                }
                weatherTemp = temp.format("%.0f") + "°";
            }
        }
    }

    // Sunrise/sunset only decide whether the clear-sky icon is a moon or a sun;
    // recomputing the ephemeris every frame would be wasteful.
    hidden function updateSun() {
        var now = Time.now();
        if (sunSecs != 0 && now.value() - sunSecs < 900) {
            return;
        }
        sunSecs = now.value();
        night = false;
        sunRiseSecs = 0;
        sunSetSecs = 0;
        sunIsRise = true;
        if (!(Toybox has :Weather)) {
            return;
        }
        var pos = null;
        var cond = Weather.getCurrentConditions();
        if (cond != null && cond has :observationLocationPosition) {
            pos = cond.observationLocationPosition;
        }
        if (pos == null && (Toybox has :Position)) {
            var pi = Position.getInfo();
            if (pi != null && pi has :position) {
                pos = pi.position;
            }
        }
        if (pos == null) {
            return;
        }
        var sr = Weather.getSunrise(pos, now);
        var ss = Weather.getSunset(pos, now);
        if (sr != null && ss != null) {
            var t = now.value();
            var rise = sr.value();
            var set = ss.value();
            if (rise > 0 && set > 0) {
                night = t < rise || t > set;
                // The group shows the next sun event: sunrise today before it
                // has happened, sunset after that, tomorrow's sunrise once the
                // sun has set.
                if (t < rise) {
                    sunRiseSecs = rise;
                    sunSetSecs = 0;
                    sunIsRise = true;
                } else if (t < set) {
                    sunRiseSecs = 0;
                    sunSetSecs = set;
                    sunIsRise = false;
                } else {
                    var next = now.add(new Time.Duration(86400));
                    var sr2 = Weather.getSunrise(pos, next);
                    sunRiseSecs = (sr2 != null && sr2.value() > t) ? sr2.value() : rise;
                    sunSetSecs = 0;
                    sunIsRise = true;
                }
            }
        }
    }

    hidden function drawMetrics(dc) {
        var info = Mon.getInfo();
        var s = iconPx();
        var iy = iconCY;
        var vy = valueCY;

        var steps = "--";
        if (distanceUnit == 0) {
            if (info has :steps && info.steps != null) {
                steps = info.steps.format("%d");
            }
        } else if (info has :distance && info.distance != null) {
            var km = info.distance / 100000.0;
            if (distanceUnit == 2) {
                km = km * 0.621371;
            }
            steps = km.format("%.1f");
        }

        var sunText = "--:--";
        var sunVal = sunIsRise ? sunRiseSecs : sunSetSecs;
        if (sunVal > 0) {
            sunText = formatClock(sunVal);
        }

        drawTwoLine(dc, weatherIconRef(), weatherTemp, (width * COL0).toNumber(), iy, s, vy,
            degreeShift(dc, weatherTemp));
        drawTwoLine(dc, sunIsRise ? sunriseIcon : sunsetIcon, sunText,
            (width * COL1).toNumber(), iy, s, vy, 0);
        drawTwoLine(dc, stepsRef, steps, (width * COL2).toNumber(), iy, s, vy, 0);
        drawBattery(dc, (width * COL3).toNumber(), iy, s, vy);
    }

    // Centers the digits of "61°" rather than the whole string: centering the
    // string makes the trailing degree push the number left of the icon.
    hidden function degreeShift(dc, text) {
        if (text.length() < 2 ||
            !text.substring(text.length() - 1, text.length()).equals("°")) {
            return 0;
        }
        var full = (dc.getTextDimensions(text, gFontValue) as Lang.Array<Lang.Number>)[0];
        var num = (dc.getTextDimensions(text.substring(0, text.length() - 1), gFontValue) as Lang.Array<Lang.Number>)[0];
        return (full - num) / 2;
    }

    // Icon above, value below, both centered on the column (dx shifts the
    // value optically, e.g. for a trailing degree sign).
    hidden function drawTwoLine(dc, ref, text, cx, iy, s, vy, dx) {
        if (ref == null) {
            return;
        }
        // s is 16 for devices without scaled drawing, so both paths center
        // the icon the same way.
        if (iconScaleOk) {
            dc.drawScaledBitmap(cx - s / 2, iy - s / 2, s, s, ref);
        } else {
            dc.drawBitmap(cx - s / 2, iy - s / 2, ref);
        }
        dc.setColor(gTheme.metricValue, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx + dx,
            vy,
            gFontValue,
            text,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // The original face's battery meter above the percentage: outline + nub
    // with the level fill.
    hidden function drawBattery(dc, cx, iy, s, vy) {
        var level = System.getSystemStats().battery.toNumber();
        var color = gTheme.metricValue;
        if (level <= 10) {
            color = 0xFF0000;
        } else if (level <= 25) {
            color = 0xFFAA00;
        }
        var mh = (s * 0.66).toNumber();
        if (mh < 8) {
            mh = 8;
        }
        var mw = (mh * 1.9).toNumber();
        var x = cx - mw / 2;
        var top = iy - mh / 2;
        var body = mw - 3; // 3px nub on the right
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawRoundedRectangle(x, top, body, mh, 2);
        dc.fillRoundedRectangle(x + body, top + mh / 4, 3, mh / 2, 1);
        var iw = body - 4;
        var ih = mh - 4;
        if (iw > 0 && ih > 0) {
            var fw = (iw * level / 100.0).toNumber();
            if (fw > 0) {
                dc.fillRectangle(x + 2, top + 2, fw, ih);
            }
        }
        dc.setColor(gTheme.metricValue, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            cx,
            vy,
            gFontValue,
            level.format("%d") + "%",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    // HH:MM for a moment of the day, in the device's 12/24 h format.
    hidden function formatClock(secs) {
        var gi = Gregorian.info(new Time.Moment(secs), Time.FORMAT_SHORT);
        var hour = gi.hour;
        if (!System.getDeviceSettings().is24Hour) {
            if (hour > 12) {
                hour -= 12;
            } else if (hour == 0) {
                hour = 12;
            }
        }
        var hs;
        if (leadingZero) {
            hs = hour.format("%02d");
        } else {
            hs = hour.format("%d");
        }
        return hs + ":" + gi.min.format("%02d");
    }

    hidden function weatherIconRef() {
        var kind = weatherKind();
        if (kind != weatherKindCached) {
            weatherKindCached = kind;
            weatherRef = WatchUi.loadResource(weatherId(kind));
        }
        return weatherRef;
    }

    hidden function weatherId(kind) {
        if (!iconScaleOk) {
            switch (kind) {
                case 1: return Rez.Drawables.IconMoonSmall;
                case 2: return Rez.Drawables.IconPartlySmall;
                case 4: return Rez.Drawables.IconCloudSmall;
                case 5: return Rez.Drawables.IconRainSmall;
                case 6: return Rez.Drawables.IconSnowSmall;
                case 7: return Rez.Drawables.IconStormSmall;
                case 8: return Rez.Drawables.IconFogSmall;
                case 9: return Rez.Drawables.IconWindSmall;
                case 0:
                default: return Rez.Drawables.IconSunSmall;
            }
        }
        switch (kind) {
            case 1: return Rez.Drawables.IconMoon;
            case 2: return Rez.Drawables.IconPartly;
            case 4: return Rez.Drawables.IconCloud;
            case 5: return Rez.Drawables.IconRain;
            case 6: return Rez.Drawables.IconSnow;
            case 7: return Rez.Drawables.IconStorm;
            case 8: return Rez.Drawables.IconFog;
            case 9: return Rez.Drawables.IconWind;
            case 0:
            default: return Rez.Drawables.IconSun;
        }
    }

    hidden function weatherKind() {
        var cond = weatherCond;
        if (cond < 0) {
            return 4;
        }
        if (cond == Weather.CONDITION_CLEAR || cond == Weather.CONDITION_FAIR ||
            cond == Weather.CONDITION_MOSTLY_CLEAR || cond == Weather.CONDITION_PARTLY_CLEAR) {
            return night ? 1 : 0;
        }
        if (cond == Weather.CONDITION_PARTLY_CLOUDY || cond == Weather.CONDITION_MOSTLY_CLOUDY ||
            cond == Weather.CONDITION_THIN_CLOUDS) {
            return 2;
        }
        if (cond == Weather.CONDITION_THUNDERSTORMS || cond == Weather.CONDITION_SCATTERED_THUNDERSTORMS ||
            cond == Weather.CONDITION_CHANCE_OF_THUNDERSTORMS || cond == Weather.CONDITION_SQUALL) {
            return 7;
        }
        if (cond == Weather.CONDITION_WINDY) {
            return 9;
        }
        var snow = [Weather.CONDITION_SNOW, Weather.CONDITION_LIGHT_SNOW, Weather.CONDITION_HEAVY_SNOW,
                    Weather.CONDITION_FLURRIES, Weather.CONDITION_CHANCE_OF_SNOW, Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW,
                    Weather.CONDITION_ICE, Weather.CONDITION_ICE_SNOW, Weather.CONDITION_HAIL];
        if (inList(cond, snow)) {
            return 6;
        }
        var rain = [Weather.CONDITION_RAIN, Weather.CONDITION_LIGHT_RAIN, Weather.CONDITION_HEAVY_RAIN,
                    Weather.CONDITION_SHOWERS, Weather.CONDITION_LIGHT_SHOWERS, Weather.CONDITION_HEAVY_SHOWERS,
                    Weather.CONDITION_SCATTERED_SHOWERS, Weather.CONDITION_DRIZZLE, Weather.CONDITION_CHANCE_OF_SHOWERS,
                    Weather.CONDITION_CHANCE_OF_RAIN_SNOW, Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN,
                    Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW, Weather.CONDITION_RAIN_SNOW,
                    Weather.CONDITION_LIGHT_RAIN_SNOW, Weather.CONDITION_HEAVY_RAIN_SNOW,
                    Weather.CONDITION_FREEZING_RAIN, Weather.CONDITION_SLEET, Weather.CONDITION_WINTRY_MIX];
        if (inList(cond, rain)) {
            return 5;
        }
        if (cond == Weather.CONDITION_FOG || cond == Weather.CONDITION_MIST || cond == Weather.CONDITION_HAZE ||
            cond == Weather.CONDITION_HAZY || cond == Weather.CONDITION_DUST || cond == Weather.CONDITION_SMOKE ||
            cond == Weather.CONDITION_SAND || cond == Weather.CONDITION_SANDSTORM || cond == Weather.CONDITION_VOLCANIC_ASH) {
            return 8;
        }
        return 4;
    }

    hidden function inList(cond, list as Lang.Array<Lang.Number>) {
        for (var i = 0; i < list.size(); i++) {
            if (cond == list[i]) {
                return true;
            }
        }
        return false;
    }

    // Up to QUOTE_ROWS lines of the wrapped phrase; longer phrases scroll one
    // line at a time.
    hidden function drawQuote(dc) {
        var phrase = gPhrases.getPhrase();
        if (phrase.length() == 0) {
            return;
        }
        var maxW = (width * quoteW).toNumber();
        var top = (height * quoteTop).toNumber();
        var bot = (height * quoteBot).toNumber();
        var avail = bot - top;
        var lineH = (dc.getTextDimensions("Ag", gFontQuote) as Lang.Array<Lang.Number>)[1];
        if (avail <= 0 || lineH <= 0) {
            return;
        }

        var rows = avail / lineH;
        if (rows > quoteRows) {
            rows = quoteRows;
        }
        if (rows < 1) {
            rows = 1;
        }

        var key = phrase + "|" + fontGen + "|" + maxW + "|" + lineH + "|" + rows;
        var lines;
        if (key.equals(quoteKey) && quoteLines != null) {
            lines = quoteLines as Lang.Array<Lang.String>;
        } else {
            lines = wrapQuote(phrase, maxW, top, avail, rows, lineH, dc) as Lang.Array<Lang.String>;
            quoteLines = lines;
            quoteKey = key;
        }

        var show = lines;
        if (lines.size() > rows) {
            var pages = lines.size() - rows + 1;
            var page = (Time.now().value() / QUOTE_SCROLL_SECS) % pages;
            show = [] as Lang.Array<Lang.String>;
            for (var k = page; k < page + rows && k < lines.size(); k++) {
                show.add(lines[k]);
            }
        }

        var blockH = show.size() * lineH;
        var y = top + (avail - blockH) / 2;
        if (y < top) {
            y = top;
        }
        dc.setColor(gTheme.phrase, Graphics.COLOR_TRANSPARENT);
        for (var j = 0; j < show.size(); j++) {
            dc.drawText(width / 2, y, gFontQuote, show[j], Graphics.TEXT_JUSTIFY_CENTER);
            y += lineH;
        }
    }

    // Wraps the phrase to the band: each line is capped at the round display's
    // chord at that row's bottom edge, so text cannot run under the bezel.
    // The row count decides the block's vertical centering, which decides the
    // limits, so it iterates to a fixed point (usually one extra pass).
    hidden function wrapQuote(text, maxW, top, avail, rows, lineH, dc) {
        var n = rows;
        var lines = null;
        var limits = [] as Lang.Array<Lang.Number>;
        for (var iter = 0; iter < 4; iter++) {
            var blockTop = top + (avail - n * lineH) / 2;
            limits = [];
            for (var i = 0; i < n; i++) {
                limits.add(chordLimit(blockTop + (i + 1) * lineH - 2, maxW));
            }
            lines = wrapLines(text, gFontQuote, limits, dc) as Lang.Array<Lang.String>;
            if (lines.size() == n) {
                return lines;
            }
            if (lines.size() > rows) {
                break;
            }
            n = lines.size();
        }
        // Scrolling (or a non-converging fit): any line can land on the
        // lowest visible row, so every line is capped at that row's width.
        var flat = [] as Lang.Array<Lang.Number>;
        var low = limits[limits.size() - 1];
        for (var i = 0; i < rows; i++) {
            flat.add(low);
        }
        return wrapLines(text, gFontQuote, flat, dc) as Lang.Array<Lang.String>;
    }

    // Widest line that stays inside a round display at vertical position y
    // (measured from the top edge). Rectangular screens use the full band.
    hidden function chordLimit(y, maxW) {
        if (width != height) {
            return maxW;
        }
        var r = width / 2;
        var dy = y - r;
        if (dy < 0) {
            dy = -dy;
        }
        var lim = 16;
        if (dy < r - 4) {
            var half = Math.sqrt((r * r - dy * dy).toFloat()).toNumber();
            lim = (half - 8) * 2;
        }
        if (lim > maxW) {
            return maxW;
        }
        if (lim < 16) {
            return 16;
        }
        return lim;
    }

    // Greedy word wrap. limits[i] is the width allowed on line i; the last
    // limit covers any further lines. A word wider than its line is truncated
    // with an ellipsis.
    hidden function wrapLines(text, font, limits as Lang.Array<Lang.Number>, dc) {
        var words = splitWords(text) as Lang.Array<Lang.String>;
        if (words.size() == 0) {
            return [text];
        }
        var lines = [] as Lang.Array<Lang.String>;
        var cur = "";
        var li = 0;
        for (var i = 0; i < words.size(); i++) {
            var lim = limits[li < limits.size() ? li : limits.size() - 1];
            var cand = cur.length() == 0 ? words[i] : cur + " " + words[i];
            var d = dc.getTextDimensions(cand, font) as Lang.Array<Lang.Number>;
            if (d[0] > lim && cur.length() > 0) {
                lines.add(cur);
                li++;
                cur = words[i];
            } else {
                cur = cand;
            }
        }
        if (cur.length() > 0) {
            lines.add(cur);
        }
        for (var j = 0; j < lines.size(); j++) {
            var limj = limits[j < limits.size() ? j : limits.size() - 1];
            var dd = dc.getTextDimensions(lines[j], font) as Lang.Array<Lang.Number>;
            if (dd[0] > limj) {
                lines[j] = truncateTo(lines[j], font, limj, dc);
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
