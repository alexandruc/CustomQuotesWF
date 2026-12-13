using Toybox.Application;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;

class Phrases {

    var quotes as Lang.Array<Lang.String>;
    var intervalSecs;

    // Quotes are shown in a shuffled deck rather than list order: every quote
    // appears once per cycle, in random order, then the deck is reshuffled.
    hidden var order as Lang.Array<Lang.Number> = [];
    hidden var pos = 0;
    hidden var shownAt = 0;

    function initialize() {
        Math.srand(Time.now().value());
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
        // Keep the running deck across settings changes (theme/apply); only a
        // changed quote count needs a new one.
        if (order.size() != quotes.size() || pos >= order.size()) {
            shuffle();
        }
    }

    // Fisher-Yates over the quote indices; the deck restarts at its first
    // shuffle.
    hidden function shuffle() {
        var idx = [] as Lang.Array<Lang.Number>;
        for (var i = 0; i < quotes.size(); i++) {
            idx.add(i);
        }
        for (var i = idx.size() - 1; i > 0; i--) {
            var j = Math.rand() % (i + 1);
            var tmp = idx[i];
            idx[i] = idx[j];
            idx[j] = tmp;
        }
        order = idx;
        pos = 0;
        shownAt = 0;
    }

    hidden function advance() {
        pos++;
        if (pos >= order.size()) {
            var prev = order[order.size() - 1];
            shuffle();
            // Never show the same quote twice in a row across a reshuffle.
            if (order.size() > 1 && order[0] == prev) {
                order[0] = order[1];
                order[1] = prev;
            }
        }
    }

    function readQuotes() as Lang.Array<Lang.Dictionary>? {
        try {
            return Application.Properties.getValue("Quotes") as Lang.Array<Lang.Dictionary>;
        } catch (e) {
            return null;
        }
    }

    // Advances only when the interval has elapsed, so the quote is stable
    // between frames. Returns "" when there are no quotes.
    function getPhrase() {
        var count = quotes.size();
        if (count == 0) {
            return "";
        }
        if (order.size() != count || pos >= order.size()) {
            shuffle();
        }
        var now = Time.now().value();
        if (shownAt == 0) {
            shownAt = now;
        } else if (now - shownAt >= intervalSecs) {
            var steps = (now - shownAt) / intervalSecs;
            // A long sleep can span many intervals; skip at most one deck.
            if (steps > count) {
                steps = steps % count;
            }
            while (steps > 0) {
                advance();
                steps--;
            }
            shownAt = now;
        }
        return quotes[order[pos]];
    }

    function count() {
        return quotes.size();
    }
}
