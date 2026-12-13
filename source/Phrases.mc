using Toybox.Application;
using Toybox.Lang;
using Toybox.Time;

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
            // fall back to the preset list baked from quotes.txt at build time.
            list = PresetQuotes.LIST;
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
