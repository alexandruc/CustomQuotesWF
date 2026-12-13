using Toybox.Application;
using Toybox.Lang;
using Toybox.Time;
using Toybox.WatchUi;

class Phrases {

    var quotes as Lang.Array<Lang.String>;
    var intervalSecs;

    function initialize() {
        quotes = [];
        reload();
    }

    // Quotes come from the "Quotes" array setting (up to 11 entries, each a
    // Dictionary with a :quote string). Empty entries are skipped.
    function reload() {
        var list = [];
        var raw = readQuotes();
        if (raw != null) {
            for (var i = 0; i < raw.size(); i++) {
                var q = raw[i][:quote];
                if (q != null && q.toString().length() > 0) {
                    list.add(q.toString());
                }
            }
        }
        if (list.size() == 0) {
            // Sideloaded / fresh installs may never seed the Quotes property;
            // fall back to the baked string resources so quotes always show.
            var fb = [Rez.Strings.Quote1, Rez.Strings.Quote2, Rez.Strings.Quote3,
                      Rez.Strings.Quote4, Rez.Strings.Quote5, Rez.Strings.Quote6,
                      Rez.Strings.Quote7, Rez.Strings.Quote8, Rez.Strings.Quote9,
                      Rez.Strings.Quote10, Rez.Strings.Quote11];
            for (var i = 0; i < fb.size(); i++) {
                list.add(WatchUi.loadResource(fb[i]) as Lang.String);
            }
        }
        quotes = list as Lang.Array<Lang.String>;

        intervalSecs = Props.getNumber("PhraseInterval", 300);
        if (intervalSecs < 30) {
            intervalSecs = 30;
        }
    }

    function readQuotes() as Lang.Array<Lang.Dictionary>? {
        try {
            return Application.Properties.getValue("Quotes") as Lang.Array<Lang.Dictionary>;
        } catch (e) {
            return null;
        }
    }

    // Rotates deterministically by wall-clock time so there is no state to
    // lose on sleep. Returns "" when the user has not entered any quotes.
    function getPhrase() {
        var count = quotes.size();
        if (count == 0) {
            return "";
        }
        var idx = (Time.now().value() / intervalSecs) % count;
        return quotes[idx];
    }

    function count() {
        return quotes.size();
    }
}
