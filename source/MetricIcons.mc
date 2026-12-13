using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Weather;
using Toybox.Lang;

// Draws the metric icons (color PNGs from resources/drawables) as the top row
// of a 2-row x 3-column table; the value labels in layout.xml form the bottom
// row. Column x fractions match the labels, content is centered in each cell.
class MetricIcons extends WatchUi.Drawable {

    hidden var XS as Lang.Array<Lang.Float> = [0.25, 0.5, 0.75];
    hidden const Y_FRAC = 0.72;

    hidden var shoeRef;
    hidden var sunriseRef;
    hidden var sunsetRef;
    hidden var sunRef;
    hidden var moonRef;
    hidden var partlyRef;
    hidden var cloudRef;
    hidden var rainRef;
    hidden var snowRef;
    hidden var stormRef;
    hidden var fogRef;
    hidden var windRef;

    function initialize(params) {
        Drawable.initialize(params);
        // Rez.Drawables.* are ResourceIds; loadResource resolves them to
        // BitmapReferences once, instead of per frame.
        shoeRef = WatchUi.loadResource(Rez.Drawables.IconShoe);
        sunriseRef = WatchUi.loadResource(Rez.Drawables.IconSunrise);
        sunsetRef = WatchUi.loadResource(Rez.Drawables.IconSunset);
        sunRef = WatchUi.loadResource(Rez.Drawables.IconSun);
        moonRef = WatchUi.loadResource(Rez.Drawables.IconMoon);
        partlyRef = WatchUi.loadResource(Rez.Drawables.IconPartly);
        cloudRef = WatchUi.loadResource(Rez.Drawables.IconCloud);
        rainRef = WatchUi.loadResource(Rez.Drawables.IconRain);
        snowRef = WatchUi.loadResource(Rez.Drawables.IconSnow);
        stormRef = WatchUi.loadResource(Rez.Drawables.IconStorm);
        fogRef = WatchUi.loadResource(Rez.Drawables.IconFog);
        windRef = WatchUi.loadResource(Rez.Drawables.IconWind);
    }

    function draw(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var s = (h * 0.055).toNumber();
        if (s < 12) {
            s = 12;
        }
        var y = (h * Y_FRAC).toNumber();

        drawIcon(dc, shoeRef, (w * XS[0]).toNumber(), y, s);
        drawIcon(dc, gSunEventIsRise ? sunriseRef : sunsetRef, (w * XS[1]).toNumber(), y, s);
        drawIcon(dc, weatherIcon(), (w * XS[2]).toNumber(), y, s);
    }

    hidden function drawIcon(dc, ref, cx, y, s) {
        dc.drawScaledBitmap(cx - s / 2, y, s, s, ref);
    }

    hidden function weatherIcon() {
        var cond = gWeatherCondition;
        if (cond == null || cond < 0) {
            return cloudRef;
        }
        if (cond == Weather.CONDITION_CLEAR || cond == Weather.CONDITION_FAIR ||
            cond == Weather.CONDITION_MOSTLY_CLEAR || cond == Weather.CONDITION_PARTLY_CLEAR) {
            // moon instead of sun after sunset
            return gIsNight ? moonRef : sunRef;
        }
        if (cond == Weather.CONDITION_PARTLY_CLOUDY || cond == Weather.CONDITION_MOSTLY_CLOUDY ||
            cond == Weather.CONDITION_THIN_CLOUDS) {
            return partlyRef;
        }
        if (cond == Weather.CONDITION_THUNDERSTORMS || cond == Weather.CONDITION_SCATTERED_THUNDERSTORMS ||
            cond == Weather.CONDITION_CHANCE_OF_THUNDERSTORMS || cond == Weather.CONDITION_SQUALL) {
            return stormRef;
        }
        if (cond == Weather.CONDITION_WINDY) {
            return windRef;
        }
        var snow = [Weather.CONDITION_SNOW, Weather.CONDITION_LIGHT_SNOW, Weather.CONDITION_HEAVY_SNOW,
                    Weather.CONDITION_FLURRIES, Weather.CONDITION_CHANCE_OF_SNOW, Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW,
                    Weather.CONDITION_ICE, Weather.CONDITION_ICE_SNOW, Weather.CONDITION_HAIL];
        if (inList(cond, snow)) {
            return snowRef;
        }
        var rain = [Weather.CONDITION_RAIN, Weather.CONDITION_LIGHT_RAIN, Weather.CONDITION_HEAVY_RAIN,
                    Weather.CONDITION_SHOWERS, Weather.CONDITION_LIGHT_SHOWERS, Weather.CONDITION_HEAVY_SHOWERS,
                    Weather.CONDITION_SCATTERED_SHOWERS, Weather.CONDITION_DRIZZLE, Weather.CONDITION_CHANCE_OF_SHOWERS,
                    Weather.CONDITION_CHANCE_OF_RAIN_SNOW, Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN,
                    Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW, Weather.CONDITION_RAIN_SNOW,
                    Weather.CONDITION_LIGHT_RAIN_SNOW, Weather.CONDITION_HEAVY_RAIN_SNOW,
                    Weather.CONDITION_FREEZING_RAIN, Weather.CONDITION_SLEET, Weather.CONDITION_WINTRY_MIX];
        if (inList(cond, rain)) {
            return rainRef;
        }
        if (cond == Weather.CONDITION_FOG || cond == Weather.CONDITION_MIST || cond == Weather.CONDITION_HAZE ||
            cond == Weather.CONDITION_HAZY || cond == Weather.CONDITION_DUST || cond == Weather.CONDITION_SMOKE ||
            cond == Weather.CONDITION_SAND || cond == Weather.CONDITION_SANDSTORM || cond == Weather.CONDITION_VOLCANIC_ASH) {
            return fogRef;
        }
        return cloudRef;
    }

    hidden function inList(cond, list as Lang.Array<Lang.Number>) {
        for (var i = 0; i < list.size(); i++) {
            if (cond == list[i]) {
                return true;
            }
        }
        return false;
    }
}
