# AGENTS.md

Instructions for AI coding agents working on this project.

## Project Overview

CustomQuotesWF is a Garmin Connect IQ **watch face** written in **Monkey C**
with a Stoic-style layout: a 24-hour chapter ring with a status arc, an
all-caps date + large `HH:MM` clock, a three-group metrics row (weather,
steps/distance, battery) between thin rules, and a centered rotating quote.
The reference design's author/title lines are omitted on purpose.

- **Language:** Monkey C (Garmin proprietary)
- **SDK:** Connect IQ 9.1.0 (min API 3.2.0)
- **Default test device:** Forerunner 970 (`fr970`, 454x454 AMOLED)
- **Developer key:** `../developer_key` (repo root of the workarea)

## Structure

```
manifest.xml                     app manifest (watchface, product list)
monkey.jungle                    build config (fr245/fr245m/fr945 append resources-legacy)
source/CustomQuotesWFApp.mc      AppBase entry; owns gTheme / gPhrases / font globals
source/CustomQuotesWFView.mc     WatchFace: ring, labels, clock, date, metrics, quote, AOD
source/CustomQuotesWFDelegate.mc on-watch Customize callbacks
source/Theme.mc                  theme palette (lattice-exact colors)
source/Phrases.mc                quote pool + rotation interval
source/Background.mc             background fill drawable
source/Props.mc                  typed settings reads with defaults
tools/gen-assets.swift           generates ring/arc/icons (see Assets)
tools/fonts/                     Roboto Condensed (OFL) used only by the generator
resources/drawables/             1024px ring + arc, 24px white/black icons, launcher icon
resources-legacy/drawables.xml   16px icon overrides for pre-API-4 devices
resources/layouts/layout.xml     just the Background drawable; the view draws the rest
resources/settings/              settings.xml (UI) + properties.xml (defaults)
resources/strings/strings.xml
```

## Quick Commands

```bash
./build.sh                 # fr970
./build.sh fr245           # legacy path (native ring, 16px icons)
./build.sh package         # release .iq
./sim.sh fr970 shot.png    # build + launch simulator + screenshot
swift tools/gen-assets.swift   # regenerate ring/arc/icon PNGs
```

## Monkey C gotchas (project-specific)

- Comments are `'` (single quote), never `//`; `using Toybox.X;`, not `import`.
- **API guards are mandatory** for optional symbols: calling a missing symbol
  aborts the app even inside `try/catch`. The view checks
  `Toybox.Graphics has :getVectorFont`, `Toybox.Graphics has :createBufferedBitmap`
  and `dc has :drawScaledBitmap`; fr245/fr945 (API 3.3) lack all three.
- Bitmap PNGs loaded with `WatchUi.loadResource` count against the face heap
  before API 4.0. Keep only the icons the row needs resident (the weather icon
  swaps on condition change) and keep legacy assets small.
- The full ring is pre-scaled once into a `BufferedBitmap` (graphics pool) and
  blitted per frame; do not scale the 1024px PNG on every update.
- `onEnterSleep`/`onExitSleep` are not perfectly reliable; `updateCadence()`
  recovers the power state from the update stream. All low-power gating goes
  through `Application.getApp().isSleeping()`.
- The quote wrap result is cached by (phrase, font generation, width); bump
  `fontGen` when fonts change.
- `Application.getApp().getProperty()` returns null for unset keys — read via
  `Props`.
- All geometry derives from `dc.getWidth()/getHeight()`; never hardcode pixels.
- Layout check: build, run in the simulator, and **look at a screenshot** —
  clipped content draws silently.

## SDK Path

```
$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.1.0-2026-03-09-6a872a80b
```
