using Toybox.Application;

// Typed property reads with defaults. Properties.getValue() throws when a key
// was never written (fresh install), so every read goes through here.
class Props {

    static function getNumber(key, def) {
        var v = read(key);
        if (v == null) {
            return def;
        }
        return v.toNumber();
    }

    static function getString(key, def) {
        var v = read(key);
        if (v == null) {
            return def;
        }
        return v.toString();
    }

    static function getBool(key, def) {
        var v = read(key);
        if (v == null) {
            return def;
        }
        return v;
    }

    static function read(key) {
        try {
            return Application.Properties.getValue(key);
        } catch (e) {
            return null;
        }
    }
}
