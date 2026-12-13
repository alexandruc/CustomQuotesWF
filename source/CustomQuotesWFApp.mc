using Toybox.Application;
using Toybox.Graphics;
using Toybox.WatchUi;

var gTheme;
var gPhrases;
var gWeatherCondition = -1;
var gIsNight = false;
var gSunEventIsRise = true;
var gSunEventSecs = 0;
// Active font preset (set from the FontStyle setting): clock, date, quote,
// metric values.
var gFontClock = Graphics.FONT_NUMBER_HOT;
var gFontSeconds = Graphics.FONT_SMALL;
var gFontDate = Graphics.FONT_TINY;
var gFontQuote = Graphics.FONT_TINY;
var gFontValue = Graphics.FONT_XTINY;
// Color of the time and date only (ClockColor setting / on-watch style);
// all other texts keep their theme colors.
var gClockColor = 0xFFFFFF;

class CustomQuotesWFApp extends Application.AppBase {

    var faceView;
    var sleeping = false;

    function initialize() {
        AppBase.initialize();
        gTheme = new Theme();
        gPhrases = new Phrases();
    }

    // In-memory on-watch Customize preview (applied while browsing, discarded
    // on Cancel): raw watchface-config styleId and decoded accent theme index.
    var previewStyle = null;
    var previewAccent = null;

    // True while launched from the on-watch settings editor; the delegate is
    // only attached in that mode (see getInitialView).
    var editMode = false;

    function onStart(state) {
        // Dictionary indexing, not the `has` operator: `has` checks object
        // members, not Dictionary keys, so it always returns false here.
        var fromEditor = false;
        var configId = null;
        if (state != null) {
            var flag = state[:launchedFromWatchFaceSettingsEditor];
            if (flag != null && flag == true) {
                fromEditor = true;
            }
            configId = state[:configId];
        }
        editMode = fromEditor;

        if (Toybox.Application has :WatchFaceConfig) {
            try {
                // On devices with the native watch face editor, the stored
                // config is the source of truth. The system relaunches the
                // face after Save without a configId, so the active settings
                // must be read via getSettings(null) on every launch.
                var settings = null;
                if (configId != null) {
                    settings = Application.WatchFaceConfig.getSettings(configId);
                } else {
                    settings = Application.WatchFaceConfig.getSettings(null);
                }
                if (settings != null) {
                    // Mirror the active config into Properties on a normal
                    // launch. Config/editor launches only preview it: Apply is
                    // persisted by the delegate, Cancel clears the preview.
                    applyWatchFaceConfig(settings, configId == null && !fromEditor);
                }
            } catch (e) {
            }
        }
    }

    // Applies a WatchFaceConfig.Settings. persist=true decodes and writes the
    // values to Properties (Apply pressed; survives restart, shared with Garmin
    // Connect). persist=false only sets in-memory overrides so the on-watch
    // Customize screen previews changes live and Cancel discards them.
    // Style ids: 0-3 = clock/date color, 4-8 = font type (FontType 0-4).
    function applyWatchFaceConfig(settings, persist) {
        if (settings == null) {
            return;
        }
        var style = settings.styleId;
        var accent = null;
        var accentColor = settings.accentColor;
        if (accentColor != null && accentColor.color != null) {
            accent = nearestTheme(accentColor.color);
        }
        previewStyle = style;
        previewAccent = accent;
        if (persist) {
            if (style != null) {
                if (style < 4) {
                    Application.Properties.setValue("ClockColor", style);
                } else {
                    Application.Properties.setValue("FontType", style - 4);
                }
            }
            if (accent != null) {
                Application.Properties.setValue("Theme", accent);
            }
            previewStyle = null;
            previewAccent = null;
        }
        onSettingsChanged();
    }

    // Property read with the on-watch preview override applied; falls back to
    // the persisted Properties value (def) when no preview is active.
    function overrideNumber(key, def) {
        if (key.equals("Theme") && previewAccent != null) {
            return previewAccent;
        }
        if (key.equals("ClockColor") && previewStyle != null && previewStyle < 4) {
            return previewStyle;
        }
        if (key.equals("FontType") && previewStyle != null && previewStyle >= 4) {
            return previewStyle - 4;
        }
        return def;
    }

    // Maps an arbitrary accent color to the closest of the four theme accents
    // (RGB distance) so any color from the on-watch palette lands on a theme.
    hidden const THEME_ACCENTS = [0x00AAAA, 0x0055AA, 0x00FFAA, 0xFFAA00];

    hidden function nearestTheme(color) {
        var best = 0;
        var bestD = 0x7FFFFFFF;
        for (var i = 0; i < THEME_ACCENTS.size(); i++) {
            var a = THEME_ACCENTS[i];
            var dr = ((color >> 16) & 0xFF) - ((a >> 16) & 0xFF);
            var dg = ((color >> 8) & 0xFF) - ((a >> 8) & 0xFF);
            var db = (color & 0xFF) - (a & 0xFF);
            var d = dr * dr + dg * dg + db * db;
            if (d < bestD) {
                bestD = d;
                best = i;
            }
        }
        return best;
    }

    function onStop(state) {
    }

    function getInitialView() {
        faceView = new CustomQuotesWFView();
        onSettingsChanged();
        if (editMode) {
            // In editor mode the system delivers config edits to the delegate.
            return [faceView, new CustomQuotesWFDelegate()];
        }
        return [faceView];
    }

    // End of an on-watch editing session: the system sends an edit event with
    // no :type. Committed changes are mirrored to Properties; a cancel must
    // discard the live preview and fall back to the persisted settings.
    function endWatchFaceEdit(committed) {
        editMode = false;
        if (committed && (Toybox.Application has :WatchFaceConfig)) {
            try {
                var active = Application.WatchFaceConfig.getSettings(null);
                if (active != null) {
                    applyWatchFaceConfig(active, true);
                    return;
                }
            } catch (e) {
            }
        }
        previewStyle = null;
        previewAccent = null;
        onSettingsChanged();
    }

    function onSettingsChanged() {
        gTheme.load();
        gPhrases.reload();
        if (faceView != null) {
            faceView.reloadSettings();
        }
        WatchUi.requestUpdate();
    }

    function isSleeping() {
        return sleeping;
    }

    function setSleep(val) {
        sleeping = val;
    }
}
