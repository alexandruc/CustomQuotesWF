# AGENTS.md

Instructions for AI coding agents working on this project.

## Project Overview

CustomQuotesWF is a Garmin Connect IQ **watch face** written in **Monkey C**:
an all-caps date + large `HH:MM` clock, a three-group metrics row (weather,
steps/distance, battery meter) between thin rules, and a large centered
rotating quote wrapped to the screen width.

- **Language:** Monkey C (Garmin proprietary)
- **SDK:** Connect IQ 9.1.0 (min API 3.2.0)
- **Default test device:** Forerunner 970 (`fr970`, 454x454 AMOLED)
- **Developer key:** `../developer_key` (repo root of the workarea)

## Structure

```
manifest.xml                     app manifest (watchface, product list)
monkey.jungle                    build config (fr245/fr245m/fr945 append resources-legacy)
source/CustomQuotesWFApp.mc      AppBase entry; owns gTheme / gPhrases / font globals
source/CustomQuotesWFView.mc     WatchFace: clock, date, metrics, quote, AOD
source/CustomQuotesWFDelegate.mc on-watch Customize callbacks
source/Theme.mc                  theme palette (lattice-exact colors)
source/Phrases.mc                quote pool + rotation interval
source/PresetQuotes.mc           GENERATED from quotes.txt (do not edit)
quotes.txt                       built-in quotes, one per line (the one place to edit)
tools/gen-quotes.py              bakes quotes.txt into source/PresetQuotes.mc
source/Background.mc             background fill drawable
source/Props.mc                  typed settings reads with defaults
resources/drawables/             original 72px row icons + launcher icon
resources/drawables/drawables.xml
resources-legacy/drawables.xml   16px icon copies for pre-API-4 devices
resources/layouts/layout.xml     just the Background drawable; the view draws the rest
resources/settings/              settings.xml (UI) + properties.xml (defaults)
resources/strings/strings.xml
```

## Quick Commands

```bash
./build.sh                 # fr970
./build.sh fr245           # legacy path (16px icons, no vector fonts)
./build.sh package         # release .iq
./sim.sh fr970 shot.png    # build + launch simulator + screenshot
python3 tools/gen-quotes.py   # bake quotes.txt (build.sh/sim.sh do this too)
```

## Monkey C gotchas (project-specific)

- Comments are `'` (single quote), never `//`; `using Toybox.X;`, not `import`.
- **API guards are mandatory** for optional symbols: calling a missing symbol
  aborts the app even inside `try/catch`. The view checks
  `Toybox.Graphics has :getVectorFont` and `dc has :drawScaledBitmap`;
  fr245/fr945 (API 3.3) lack both.
- Bitmap PNGs loaded with `WatchUi.loadResource` count against the face heap
  before API 4.0. Keep only the icons the row needs resident (the weather icon
  swaps on condition change) and keep legacy assets small.
- The battery meter is drawn with `Dc` primitives (rounded rect + nub + level
  fill), not a bitmap.
- The metrics row is four two-line groups (icon above a centered value) at
  0.125/0.375/0.625/0.875 of the width. The value font is chosen once per font
  change in `fitValueFont(dc)`: a vector face steps its size down until
  "12345", "03:28" and "100%" fit a column, system fonts step down
  `FONT_SMALL` → `FONT_TINY` → `FONT_XTINY` (the `Compact` style keeps
  `FONT_XTINY`). `layoutMetrics(dc)` then centers the icon+value pair in the
  band with equal margins and a fixed gap, using the fitted value's line
  height. The temperature is centered on its digits, not the string: a
  trailing `°` would otherwise push the number left of the icon
  (`degreeShift`). A compact screen also moves the date/time/rules down
  (round-edge crop) and caps the quote at two rows inside a narrower band.
- The sun group shows the next event: sunrise today, sunset after that,
  tomorrow's sunrise once the sun has set (`UpdateSun` may call the ephemeris
  for `now + 1 day` once per 15 minutes).
- `onEnterSleep`/`onExitSleep` are not perfectly reliable; `updateCadence()`
  recovers the power state from the update stream. All low-power gating goes
  through `Application.getApp().isSleeping()`.
- The quote wrap is bezel-aware: `wrapQuote` caps each line at the round
  display's chord at that row's bottom edge (`chordLimit`), iterating since the
  row count sets the block's centering. Up to three rows show; longer phrases
  scroll one line at a time. The result is cached by (phrase, font generation,
  width, line height, rows); bump `fontGen` when fonts change.
- Quotes rotate through a shuffled deck (`Phrases.order`): Fisher-Yates on the
  indices seeded from `Math.srand`, no repeats within a cycle, and the last
  quote of one deck never opens the next. `PhraseInterval` still sets the
  dwell time; the deck advances by elapsed intervals, so a long sleep skips at
  most one cycle.
- Built-in quotes live only in `quotes.txt`; `source/PresetQuotes.mc` and the
  settings defaults are gone. Never hand-edit `PresetQuotes.mc` — the build
  regenerates it, and `Phrases` uses it when the Quotes property is unset.
- `Application.getApp().getProperty()` returns null for unset keys — read via
  `Props`.
- All geometry derives from `dc.getWidth()/getHeight()`; never hardcode pixels.
- Layout check: build, run in the simulator, and **look at a screenshot** —
  clipped content draws silently.

## SDK Path

```
$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.1.0-2026-03-09-6a872a80b
```
