using Toybox.Application;
using Toybox.Lang;
using Toybox.WatchUi;

// Input delegate that receives on-watch Customize edits. Must be returned from
// getInitialView() as [view, delegate] while the watch face settings editor is
// active (state[:launchedFromWatchFaceSettingsEditor]).
class CustomQuotesWFDelegate extends WatchUi.WatchFaceDelegate {

    function initialize() {
        WatchFaceDelegate.initialize();
    }

    // :committed is false while the user browses options (live preview, nothing
    // persisted) and true when Apply is pressed (persist to Properties).
    function onWatchFaceConfigEdited(options as {:configId as Application.WatchFaceConfig.Id, :type as WatchUi.WatchFaceConfigType?, :committed as Lang.Boolean}) {
        var committed = options[:committed];
        var id = options[:configId];
        var type = options[:type];
        if (type == null) {
            // No :type means the previous editing session ended: Apply if
            // committed, otherwise discard the live preview (Cancel).
            Application.getApp().endWatchFaceEdit(committed);
            WatchUi.requestUpdate();
            return;
        }
        if (id != null && Toybox.Application has :WatchFaceConfig) {
            try {
                var settings = Application.WatchFaceConfig.getSettings(id);
                Application.getApp().applyWatchFaceConfig(settings, committed);
                WatchUi.requestUpdate();
                return;
            } catch (e) {
            }
        }
        WatchUi.requestUpdate();
    }
}
