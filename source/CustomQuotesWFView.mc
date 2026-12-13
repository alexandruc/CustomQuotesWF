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

// Stoic layout: a 24-hour chapter ring with a status arc on the upper right,
// the date and HH:MM, a three-group metrics row between two thin rules, and a
// centered quote. The reference design's author/title lines are intentionally
// omitted. Low power shows only the time (burn-in/battery).
class CustomQuotesWFView extends WatchUi.WatchFace {

    hidden var width = 0;
    hidden var height = 0;

    hidden var dateFormat = 2;
    hidden var distanceUnit = 0;
    hidden var leadingZero = true;

    hidden var typefaceFaces = null; // face-name fallback list, null = system fonts
    hidden var quotePx = 0;          // sized vector quote font in px (0 = system enum)
    hidden var fontGen = 0;          // invalidates the cached quote layout

    // Bitmap assets; the white/black pair is chosen by the theme background.
    hidden var ringRef = null;
    hidden var labelsRef = null;
    hidden var stepsRef = null;
    hidden var boltRef = null;

    // One weather icon at a time, loaded on change (heap-friendly on old devices).
    hidden var weatherRef = null;
    hidden var weatherKindCached = -1;
    // Full chapter ring needs the API 4.0 graphics pool; older devices use the
    // native simplified ring instead.
    hidden var richAssets = true;

    // Ring + status arc pre-scaled once into the graphics pool (null = fallback
    // to per-frame drawScaledBitmap).
    hidden var backdrop = null;

    hidden var quoteLines as Lang.Array<Lang.String>? = null;
    hidden var quoteKey = "";
    hidden var weatherSecs = 0;
    hidden var weatherCond = -1;
    hidden var weatherTemp = "--";
    hidden var sunSecs = 0;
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

    // Layout, as fractions of the screen size.
    hidden const DATE_Y = 0.135;
    hidden const TIME_Y = 0.292;
    hidden const RULE1_Y = 0.387;
    hidden const RULE2_Y = 0.471;
    hidden const ROW_Y = 0.424;
    hidden const RULE_X0 = 0.13;
    hidden const RULE_X1 = 0.87;
    hidden const COL0 = 0.25;
    hidden const COL1 = 0.50;
    hidden const COL2 = 0.75;
    hidden const ICON_FRAC = 0.055;
    hidden const QUOTE_TOP = 0.50;
    hidden const QUOTE_BOT = 0.73;
    hidden const QUOTE_W = 0.74;
    hidden const QUOTE_SCROLL_SECS = 4;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc) {
        setLayout(Rez.Layouts.WatchFace(dc));
        width = dc.getWidth();
        height = dc.getHeight();
        richAssets = (Toybox.Graphics has :createBufferedBitmap) && (dc has :drawScaledBitmap);
        applyFonts();
        loadAssets();
        rebuildBackdrop();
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
            rebuildBackdrop();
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
        if (ft > 0 && ft < TYPE_FACES.size() && height != null && height > 0) {
            typefaceFaces = TYPE_FACES[ft];
            var clockFont = typefaceAt((height * 0.26).toNumber());
            if (clockFont != null) {
                gFontClock = clockFont;
                gFontDate = typefaceAt((height * 0.065).toNumber());
                quotePx = (height * 0.052).toNumber();
                gFontQuote = typefaceAt(quotePx);
                gFontValue = typefaceAt((height * 0.052).toNumber());
            } else {
                typefaceFaces = null;
                quotePx = 0;
                applySystemPreset(fs);
            }
        }
        fontGen++;
    }

    hidden function applySystemPreset(fs) {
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
        gFontQuote = Graphics.FONT_TINY;
        gFontValue = Graphics.FONT_TINY;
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

    // White assets on dark themes, black assets on the light theme. Only the
    // three icons the row needs are resident; the weather icon swaps on change.
    hidden function loadAssets() {
        ringRef = null;
        labelsRef = null;
        weatherRef = null;
        weatherKindCached = -1;
        if (gTheme.background == 0xFFFFFF) {
            stepsRef = WatchUi.loadResource(Rez.Drawables.IconStepsB);
            boltRef = WatchUi.loadResource(Rez.Drawables.IconBoltB);
            if (richAssets) {
                ringRef = WatchUi.loadResource(Rez.Drawables.RingBlack);
                labelsRef = WatchUi.loadResource(Rez.Drawables.ArcLabels);
            }
        } else {
            stepsRef = WatchUi.loadResource(Rez.Drawables.IconStepsW);
            boltRef = WatchUi.loadResource(Rez.Drawables.IconBoltW);
            if (richAssets) {
                ringRef = WatchUi.loadResource(Rez.Drawables.RingWhite);
                labelsRef = WatchUi.loadResource(Rez.Drawables.ArcLabels);
            }
        }
    }

    // BufferedBitmapReference on API 4.0+; the direct constructor on older
    // devices (which have no createBufferedBitmap).
    hidden function allocBuffer() {
        var opts = {:width => width, :height => height};
        if (Toybox.Graphics has :createBufferedBitmap) {
            return Graphics.createBufferedBitmap(opts).get();
        }
        return new Graphics.BufferedBitmap(opts);
    }

    // Bake the chapter ring and status arc into one screen-sized buffer: one
    // textured blit per frame instead of scaling a 1024px PNG.
    hidden function rebuildBackdrop() {
        backdrop = null;
        if (width <= 0 || height <= 0 || ringRef == null) {
            return;
        }
        try {
            var buf = allocBuffer();
            var d = buf.getDc();
            d.setColor(gTheme.background, gTheme.background);
            d.clear();
            d.drawScaledBitmap(0, 0, width, height, ringRef);
            if (labelsRef != null) {
                d.drawScaledBitmap(0, 0, width, height, labelsRef);
            }
            backdrop = buf;
        } catch (e) {
            backdrop = null;
        }
    }

    function onUpdate(dc) {
        updateCadence();
        updateWeather();
        updateSun();

        View.onUpdate(dc);

        var sleeping = Application.getApp().isSleeping();
        if (!sleeping) {
            if (richAssets) {
                drawBackdrop(dc);
            } else {
                drawSimpleRing(dc);
            }
        }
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

    hidden function drawBackdrop(dc) {
        if (backdrop != null) {
            dc.drawBitmap(0, 0, backdrop);
            return;
        }
        if (ringRef != null) {
            dc.drawScaledBitmap(0, 0, width, height, ringRef);
        }
        if (labelsRef != null) {
            dc.drawScaledBitmap(0, 0, width, height, labelsRef);
        }
    }

    // Simplified chapter ring for devices without the graphics pool: upright
    // numerals and odd-hour dots drawn with the small system font.
    hidden function drawSimpleRing(dc) {
        var cx = width / 2;
        var cy = height / 2;
        var r = (width * 0.44).toNumber();
        var font = Graphics.FONT_XTINY;
        dc.setColor(gTheme.metricValue, Graphics.COLOR_TRANSPARENT);
        for (var h = 0; h < 24; h += 2) {
            if (h == 2) {
                continue;
            }
            var a = h * 15.0 * Math.PI / 180.0;
            var label = (h == 0 ? 24 : h).format("%02d");
            dc.drawText(
                cx + r * Math.sin(a),
                cy - r * Math.cos(a),
                font,
                label,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
        for (var odd = 1; odd < 24; odd += 2) {
            var deg = odd * 15;
            if (deg > 0 && deg < 60) {
                continue;
            }
            var b = deg * Math.PI / 180.0;
            dc.fillCircle(cx + (r + 3) * Math.sin(b), cy - (r + 3) * Math.cos(b), 1);
        }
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
            (height * TIME_Y).toNumber(),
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
            (height * DATE_Y).toNumber(),
            gFontDate,
            text.toUpper(),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );
    }

    hidden function drawRules(dc) {
        dc.setColor(gTheme.metricLabel, Graphics.COLOR_TRANSPARENT);
        var x0 = (width * RULE_X0).toNumber();
        var x1 = (width * RULE_X1).toNumber();
        var y1 = (height * RULE1_Y).toNumber();
        var y2 = (height * RULE2_Y).toNumber();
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

    // Sunrise/sunset only decide whether the weather icon is a moon or a sun;
    // recomputing the ephemeris every frame would be wasteful.
    hidden function updateSun() {
        var now = Time.now();
        if (sunSecs != 0 && now.value() - sunSecs < 900) {
            return;
        }
        sunSecs = now.value();
        night = false;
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
            night = t < sr.value() || t > ss.value();
        }
    }

    hidden function drawMetrics(dc) {
        var info = Mon.getInfo();
        var s = (height * ICON_FRAC).toNumber();
        if (s < 10) {
            s = 10;
        }
        var y = (height * ROW_Y).toNumber();
        var gap = (width * 0.010).toNumber();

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
        var level = System.getSystemStats().battery.toNumber();
        var battery = level.format("%d") + "%";

        drawGroup(dc, weatherIconRef(), weatherTemp, (width * COL0).toNumber(), y, s, gap);
        drawGroup(dc, stepsRef, steps, (width * COL1).toNumber(), y, s, gap);
        drawGroup(dc, boltRef, battery, (width * COL2).toNumber(), y, s, gap);
    }

    // Icon + value on one line, the pair centered on the column.
    hidden function drawGroup(dc, ref, text, cx, y, s, gap) {
        if (ref == null) {
            return;
        }
        // drawScaledBitmap is API 4.0; older devices get 16px sources instead
        // (resources-legacy) and draw them as-is.
        var scaled = dc has :drawScaledBitmap;
        var icon = scaled ? s : 16;
        var tw = dc.getTextWidthInPixels(text, gFontValue);
        var total = icon + gap + tw;
        var x = cx - total / 2;
        if (x < 2) {
            x = 2;
        }
        if (scaled) {
            dc.drawScaledBitmap(x, y - s / 2, s, s, ref);
        } else {
            dc.drawBitmap(x, y - icon / 2, ref);
        }
        dc.setColor(gTheme.metricValue, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            x + s + gap,
            y,
            gFontValue,
            text,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
        );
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
        var light = gTheme.background == 0xFFFFFF;
        switch (kind) {
            case 1: return light ? Rez.Drawables.WxMoonB : Rez.Drawables.WxMoonW;
            case 2: return light ? Rez.Drawables.WxPartlyDayB : Rez.Drawables.WxPartlyDayW;
            case 3: return light ? Rez.Drawables.WxPartlyNightB : Rez.Drawables.WxPartlyNightW;
            case 4: return light ? Rez.Drawables.WxCloudB : Rez.Drawables.WxCloudW;
            case 5: return light ? Rez.Drawables.WxRainB : Rez.Drawables.WxRainW;
            case 6: return light ? Rez.Drawables.WxSnowB : Rez.Drawables.WxSnowW;
            case 7: return light ? Rez.Drawables.WxStormB : Rez.Drawables.WxStormW;
            case 8: return light ? Rez.Drawables.WxFogB : Rez.Drawables.WxFogW;
            case 9: return light ? Rez.Drawables.WxWindB : Rez.Drawables.WxWindW;
            case 0:
            default: return light ? Rez.Drawables.WxSunB : Rez.Drawables.WxSunW;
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
            return night ? 3 : 2;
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

    hidden function drawQuote(dc) {
        var phrase = gPhrases.getPhrase();
        if (phrase.length() == 0) {
            return;
        }
        var maxW = (width * QUOTE_W).toNumber();
        var top = (height * QUOTE_TOP).toNumber();
        var bot = (height * QUOTE_BOT).toNumber();
        var avail = bot - top;
        var lineH = (dc.getTextDimensions("Ag", gFontQuote) as Lang.Array<Lang.Number>)[1];
        if (avail <= 0 || lineH <= 0) {
            return;
        }

        var key = phrase + "|" + fontGen + "|" + maxW;
        var lines;
        if (key.equals(quoteKey) && quoteLines != null) {
            lines = quoteLines as Lang.Array<Lang.String>;
        } else {
            lines = wrapLines(phrase, gFontQuote, maxW, dc) as Lang.Array<Lang.String>;
            quoteLines = lines;
            quoteKey = key;
        }

        var rows = 1;
        if (lineH * 2 <= avail) {
            rows = 2;
        }
        if (lineH * 3 <= avail) {
            rows = 3;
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

    // Greedy word wrap; a word wider than the band is truncated with an ellipsis.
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
