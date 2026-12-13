using Toybox.Application;
using Toybox.Graphics;

// Palette for the Stoic layout. Colors stay on the 4x4x4 quantization lattice
// (00/55/AA/FF per channel) so MIP displays render exactly what is chosen.
class Theme {

    static const THEME_DARK = 0;
    static const THEME_LIGHT = 1;
    static const THEME_NEON = 2;
    static const THEME_SOLAR = 3;

    var background;
    var time;
    var phrase;
    var metricValue;
    var metricLabel;

    function initialize() {
        load();
    }

    function load() {
        var sel = Props.getNumber("Theme", THEME_DARK);
        // On-watch Customize preview override (not yet persisted).
        try {
            var app = Application.getApp();
            if (app != null && app has :overrideNumber) {
                sel = app.overrideNumber("Theme", sel);
            }
        } catch (e) {
        }

        switch (sel) {
            case THEME_LIGHT:
                background = 0xFFFFFF;
                time = 0x000000;
                phrase = 0x000000;
                metricValue = 0x000000;
                metricLabel = 0xAAAAAA;
                break;
            case THEME_NEON:
                background = 0x000000;
                time = 0x00FFAA;
                phrase = 0xFFAA00;
                metricValue = 0xFFFFFF;
                metricLabel = 0x55FFAA;
                break;
            case THEME_SOLAR:
                background = 0x000000;
                time = 0xFFAA00;
                phrase = 0xAAAAAA;
                metricValue = 0xFFFFFF;
                metricLabel = 0xAA5500;
                break;
            case THEME_DARK:
            default:
                background = 0x000000;
                time = 0xFFFFFF;
                phrase = 0xFFFFFF;
                metricValue = 0xFFFFFF;
                metricLabel = 0xAAAAAA;
                break;
        }
    }
}
