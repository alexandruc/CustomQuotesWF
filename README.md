# CustomQuotesWF

A Garmin Connect IQ watch face in Monkey C, inspired by
[RunnerAttitude](https://github.com/jchabsi/RunnerAttitude).

## Features

- Large clock (moved up) with optional seconds and leading zero (respects 12/24h setting)
- Date in four formats, small font
- Up to 5 custom quotes (array setting, preloaded with 5 defaults; falls back to the baked quotes until the setting is seeded); short quotes render on one centered row, longer quotes wrap to a second centered row, still-too-wide lines are truncated with an ellipsis
- Metrics as a 2-row x 3-column table (color Twemoji icons row + centered values row): steps / distance (steps, km, miles), next sunrise/sunset event (icon + time, respects 12/24h), current weather temperature + condition icon (device unit, moon at night via sunrise/sunset computed from the weather location or GPS); values in the small font, truncated with an ellipsis if they would not fit

- Battery icon centered at the top with the percentage drawn inside it; the fill height/width matches the real charge level, with level colors
- Four color themes (Dark, Light, Neon, Solar) — all colors on the MIP 4x4x4 lattice

## Settings

On the watch itself (System 5.1+, e.g. fr970), selecting the face shows a
**Customize** entry: `resources/configs/watchface.xml` exposes
style presets (mapped to Font style) and accent colors (mapped to the nearest
theme) via `Application.WatchFaceConfig`; choices are mirrored into the app
properties so Garmin Connect and the watch share one source of truth.

All options live in Garmin Connect (Connect IQ app settings): theme, up to 5 quotes,
quote change interval, show seconds, leading zero, date format, distance unit,
(the quote auto-fits: it wraps to 2 rows, shrinking the font if the band
between date and icons is too small, so rows never overlap),
battery percentage, font style (Default / Large text / Compact / Mild numbers —
applies to clock, date, quote and metric values), font type (System / Roboto /
Roboto Condensed / Condensed Bold / Italic — rendered as sized vector fonts via
`Graphics.getVectorFont`, pixel sizes proportional to screen height; falls back
to the system bitmap fonts on devices without those faces). See `resources/settings/`.

## Build

Requires the Connect IQ SDK (9.1.0) and the developer key at `../developer_key`.

```bash
./build.sh            # bin/CustomQuotesWF.prg for fr970
./build.sh fr965      # another device
./build.sh package    # bin/CustomQuotesWF.iq for all products in manifest.xml
monkeydo bin/CustomQuotesWF.prg fr970   # run in the simulator
```
