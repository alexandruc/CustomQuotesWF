# CustomQuotesWF

A Garmin Connect IQ watch face in Monkey C, inspired by
[RunnerAttitude](https://github.com/jchabsi/RunnerAttitude), with a Stoic-style
layout: a 24-hour chapter ring, a status arc, date + time, a metrics row and a
rotating quote.

## Features

- Stoic layout: 24-hour chapter ring (numerals every 2 h, rotated with the
  dial) and a red/cyan status arc on the upper right (`NO-FLY TIME · ALT TZ`).
- All-caps date (weekday format by default) and a large `HH:MM` clock
  (respects the 12/24 h setting).
- Metrics row between two thin rules: weather icon + temperature, steps or
  distance, battery percentage.
- Up to 11 custom quotes; short quotes render on one line, longer ones wrap
  to three centered lines, and longer-than-three-line quotes scroll one line
  at a time. No author/title lines.
- Always-on/low power renders only the time (burn-in and battery friendly).
- Four color themes (Dark, Light, Neon, Solar; MIP 4x4x4 lattice colors),
  time/date color override, font style preset and vector font type
  (Roboto / Condensed / Condensed Bold / Italic). The Light theme switches the
  ring and icons to their black variants.
- Responsive: API 4+ devices use the full 1024px ring/status asset baked once
  into the graphics pool; pre-API-4 devices (fr245/fr245m/fr945) draw a native
  simplified ring and use 16px icon variants from `resources-legacy/`.

## Settings

On the watch itself (System 5.1+, e.g. fr970), selecting the face shows a
**Customize** entry: `resources/configs/watchface.xml` exposes style presets
(clock/date color or font type) and accent colors (mapped to the nearest
theme) via `Application.WatchFaceConfig`; choices preview live and are
mirrored into the app properties on Apply, so Garmin Connect and the watch
share one source of truth.

Garmin Connect settings: theme, up to 11 quotes, quote change interval,
leading zero, date format, steps/distance, font style, font type and
time/date color. See `resources/settings/`.

## Assets

The chapter ring, status arc and metric icons are generated, not hand-drawn:

```bash
swift tools/gen-assets.swift
```

This writes `resources/drawables/` (1024px ring/arc and 24px icons) and
`resources-legacy/` (16px icons for pre-API-4 devices). It needs
`tools/fonts/RobotoCondensed[wght].ttf` (Roboto Condensed, SIL OFL; the
license is next to it) and runs from the project root.

## Build

Requires the Connect IQ SDK (9.1.0) and the developer key at `../developer_key`.

```bash
./build.sh            # bin/CustomQuotesWF.prg for fr970
./build.sh fr965      # another device
./build.sh package    # bin/CustomQuotesWF.iq for all products in manifest.xml
monkeydo bin/CustomQuotesWF.prg fr970   # run in the simulator
```
