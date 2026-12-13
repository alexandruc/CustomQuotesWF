# AGENTS.md

Instructions for AI coding agents working on this project.

## Project Overview

CustomQuotesWF is a Garmin Connect IQ **watch face** written in **Monkey C**, inspired by
[jchabsi/RunnerAttitude](../RunnerAttitude): big clock, date, motivational phrase
(rotating custom quotes, wrapped to 2 centered rows when too wide), a 2x3
metrics table (color icons + values: steps/distance, next sunrise/sunset,
weather with moon at night), and a battery
indicator centered at the top. Color themes and all options are configurable through
Garmin Connect / Connect IQ settings (`resources/settings/`).

- **Language:** Monkey C (Garmin proprietary)
- **SDK:** Connect IQ 9.1.0 (min API 3.2.0), on PATH as `monkeyc` / `monkeydo`
- **Default test device:** Forerunner 970 (`fr970`, 454x454 AMOLED)
- **Developer key:** `../developer_key` (repo root of the workarea)

## Structure

```
manifest.xml                  app manifest (watchface, product list)
monkey.jungle                 build config
source/CustomQuotesWFApp.mc       AppBase entry, owns globals gTheme / gPhrases
source/CustomQuotesWFView.mc      WatchFace view: layout, metrics, phrase, captions
source/Theme.mc               color themes (lattice-exact colors)
source/Phrases.mc             motivational phrase list + mode/interval logic
source/Clock.mc               big time drawable (id "Clock")
source/MetricIcons.mc         color metric/weather icons (top row of the 2x4 table)
source/BatteryMeter.mc        battery icon drawable (id "Battery")
source/Background.mc         background fill drawable
source/Props.mc               typed settings reads with defaults
resources/layouts/layout.xml  watch face layout
resources/settings/           settings.xml (UI) + properties.xml (defaults)
resources/strings/strings.xml
resources/drawables/          launcher icon
```

## Quick Commands

```bash
# Build for the default sim device (fr970)
./build.sh

# Build for another installed device
./build.sh fr965

# Package release .iq for every product in the manifest
./build.sh package

# Run in the simulator
monkeydo bin/CustomQuotesWF.prg fr970

# Build + launch in one shot
./build.sh fr970 && monkeydo bin/CustomQuotesWF.prg fr970
```

## Monkey C gotchas (project-specific)

- Comments are `'` (single quote), never `//`.
- `using Toybox.X;` not `import`.
- Top-level `var gTheme;` in `CustomQuotesWFApp.mc` is a shared global used by all modules.
- Layout drawables are instantiated with an initialize(params) dictionary; always call
  `Drawable.initialize(params)`.
- `Application.getApp().getProperty(key)` returns null for unset keys — read via `Props`.
- All geometry is derived from `dc.getWidth()/getHeight()` ratios; never hardcode
  pixel Y for a 240px screen.
- Layout bug check: build, run in the simulator, and **look at a screenshot** —
  clipped content draws silently with no warning.

## SDK Path

```
$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-9.1.0-2026-03-09-6a872a80b
```

Simulator devices are installed under
`$HOME/Library/Application Support/Garmin/ConnectIQ/Devices`.
