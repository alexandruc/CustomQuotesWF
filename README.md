# CustomQuotesWF

A Garmin Connect IQ watch face in Monkey C, inspired by
[RunnerAttitude](https://github.com/jchabsi/RunnerAttitude): an all-caps date,
a large `HH:MM` clock, a three-group metrics row between two thin rules, and a
large rotating quote.

## Features

- All-caps date (weekday format by default) and a large `HH:MM` clock
  (respects the 12/24 h setting).
- Metrics row between two thin rules: four two-line groups (icon above the
  value) — weather + temperature, the next sunrise/sunset time, steps or
  distance, and the original face's battery meter + percentage. The row reuses
  the original face's icon art (`icon_*.png`); five-digit step counts fit.
- Built-in quotes come from `quotes.txt` (one per line), baked in at build
  time; quotes set in Garmin Connect (up to 11) replace them. Quotes are shown
  in random order (a shuffled deck: each quote once per cycle, never the same
  one twice in a row, re-shuffled when the list is exhausted). Text is wrapped
  at a large size and tapered per line to stay inside the round bezel; short
  quotes render on one line, up to three lines are shown (two on compact 240px
  screens), and longer quotes scroll one line at a time.
  No author/title lines.
- Always-on/low power renders only the time (burn-in and battery friendly).
- Four color themes (Dark, Light, Neon, Solar; MIP 4x4x4 lattice colors),
  time/date color override, font style preset and vector font type
  (Roboto / Condensed / Condensed Bold / Italic).
- Responsive: API 4+ devices scale the 72px icons to the row height; pre-API-4
  devices (fr245/fr245m/fr945) use 16px copies from `resources-legacy/` and a
  vector-font-free layout.

## Adding quotes

Edit `quotes.txt` (one quote per line; blank lines and `#` comments are
ignored) and rebuild — `./build.sh` and `./sim.sh` run
`tools/gen-quotes.py`, which writes `source/PresetQuotes.mc`. Do not edit that
generated file.

## Settings

On the watch itself (System 5.1+, e.g. fr970), selecting the face shows a
**Customize** entry: `resources/configs/watchface.xml` exposes style presets
(clock/date color or font type) and accent colors (mapped to the nearest
theme) via `Application.WatchFaceConfig`; choices preview live and are
mirrored into the app properties on Apply, so Garmin Connect and the watch
share one source of truth.

Garmin Connect settings: theme, up to 11 quotes (overriding `quotes.txt`),
quote change interval, leading zero, date format, steps/distance, font style,
font type and time/date color. See `resources/settings/`.

## Assets

Row icons are the face's original 72px PNGs in `resources/drawables/`;
`resources-legacy/` holds 16px copies used by pre-API-4 devices. The battery
meter is drawn (outline, nub, level fill), not a bitmap. Everything else is
drawn with the `Dc` API, so there are no generated assets to rebuild.

## Build

Requires the Connect IQ SDK (9.1.0) and the developer key at `../developer_key`.

```bash
./build.sh            # bin/CustomQuotesWF.prg for fr970
./build.sh fr965      # another device
./build.sh package    # bin/CustomQuotesWF.iq for all products in manifest.xml
monkeydo bin/CustomQuotesWF.prg fr970   # run in the simulator
```
