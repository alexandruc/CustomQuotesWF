using Toybox.Application;
using Toybox.Graphics;

class Theme {

    static const THEME_DARK = 0;
    static const THEME_LIGHT = 1;
    static const THEME_NEON = 2;
    static const THEME_SOLAR = 3;

    var background;
    var time;
    var seconds;
    var date;
    var phrase;
    var metricValue;
    var metricLabel;
    var trackLine;
    var trackProgress;
    var batteryOk;
    var batteryLow;
    var batteryCritical;
    var batteryText;

    function initialize() {
        load();
    }

    // All colors stay on the 4x4x4 quantization lattice (00/55/AA/FF per
    // channel) so MIP displays render exactly the color chosen here.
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
                seconds = 0x555555;
                date = 0x0055AA;
                phrase = 0x0055AA;
                metricValue = 0x000000;
                metricLabel = 0x555555;
                trackLine = 0xAAAAAA;
                trackProgress = 0x0055AA;
                batteryOk = 0x005500;
                batteryLow = 0xFFAA00;
                batteryCritical = 0xFF0000;
                batteryText = 0xFFFFFF;
                break;
            case THEME_NEON:
                background = 0x000000;
                time = 0x00FFAA;
                seconds = 0xFF00AA;
                date = 0x00AAAA;
                phrase = 0xFFAA00;
                metricValue = 0xFFFFFF;
                metricLabel = 0x55FFAA;
                trackLine = 0x005555;
                trackProgress = 0x00FFAA;
                batteryOk = 0x00AA00;
                batteryLow = 0xFFAA00;
                batteryCritical = 0xFF0055;
                batteryText = 0xFFFFFF;
                break;
            case THEME_SOLAR:
                background = 0x000000;
                time = 0xFFAA00;
                seconds = 0xFF5500;
                date = 0xFFAA00;
                phrase = 0xAAAAAA;
                metricValue = 0xFFFFFF;
                metricLabel = 0xAA5500;
                trackLine = 0x555500;
                trackProgress = 0xFFAA00;
                batteryOk = 0x55AA00;
                batteryLow = 0xFFAA00;
                batteryCritical = 0xFF0000;
                batteryText = 0xFFFFFF;
                break;
            case THEME_DARK:
            default:
                background = 0x000000;
                time = 0xFFFFFF;
                seconds = 0xAAAAAA;
                date = 0x00AAAA;
                phrase = 0x00AAAA;
                metricValue = 0xFFFFFF;
                metricLabel = 0xAAAAAA;
                trackLine = 0x111111;
                trackProgress = 0x00FFAA;
                batteryOk = 0x00AA00;
                batteryLow = 0xFFAA00;
                batteryCritical = 0xFF0000;
                batteryText = 0xFFFFFF;
                break;
        }
    }
}
