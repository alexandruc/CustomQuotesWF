# CustomQuotesWF

A Garmin Connect IQ watch face in Monkey C, inspired by
[RunnerAttitude](https://github.com/jchabsi/RunnerAttitude): an all-caps date,
a large `HH:MM` clock, a four-group metrics band between two thin rules, and a
large rotating quote.

![CustomQuotesWF on a Forerunner 970](screenshots/face_fr970_dark.png)

| Light | Neon | Solar | Forerunner 245 (240 px) |
|---|---|---|---|
| ![Light theme](screenshots/face_fr970_light.png) | ![Neon theme](screenshots/face_fr970_neon.png) | ![Solar theme](screenshots/face_fr970_solar.png) | ![fr245](screenshots/face_fr245.png) |

Screenshots are simulator captures, cropped to the watch face: 454×454 on the
fr970, 240×240 on the fr245, all from the current build (`./sim.sh <device>`).

## Features

- All-caps date (four formats, optional leading zero) and a large `HH:MM`
  clock (respects the 12/24 h setting).
- Metrics band between two thin rules: four groups, each with the icon centered
  above its value — current weather icon + temperature, the **next**
  sunrise/sunset time, steps or distance, and a battery meter + percentage.
  Icons and values are centered as a pair in the band; five-digit step counts
  are fit by stepping the value font down so columns never overlap.
- The row reuses the original face's 72 px icon art (`icon_*.png`), scaled to
  the band. Devices without `drawScaledBitmap` (fr245-class and some API 5.x
  MIP watches such as fr255s/fr255sm) fall back to the 16 px copies
  (`Icon*Small`) at native size; the capability is probed once at layout.
- Built-in quotes come from `quotes.txt` (one per line), baked in at build
  time; a `Quotes` list set in Garmin Connect (up to 11 entries) replaces them.
  That list is editable only for store/beta installs — Garmin Connect builds
  the settings form from the store listing, so a sideloaded `.prg` reads just
  its baked defaults.
  Quotes appear in **random order**: a shuffled deck shows every quote once per
  cycle, never repeats one across a shuffle, and reshuffles when exhausted.
  Text wraps to the screen width at a large size, tapers each line to stay
  inside the round bezel, shows up to three lines (two on 240 px screens), and
  scrolls one line at a time for longer quotes. Font sizes scale with the
  display, and the quote size applies to every font type.
  No author/title lines.
- Always-on/low power renders only the time (burn-in and battery friendly).
- Four color themes (Dark, Light, Neon, Solar; MIP 4x4x4 lattice colors),
  time/date color override, font style preset and vector font type
  (System, Roboto, Condensed, Condensed Bold, Italic).

## Adding quotes

Edit `quotes.txt` (one quote per line; blank lines and `#` comments are
ignored) and rebuild — `./build.sh` and `./sim.sh` run
`tools/gen-quotes.py`, which writes `source/PresetQuotes.mc`. Do not edit that
generated file.

## Settings

On the watch itself (System 5.1+, e.g. fr970), selecting the face shows a
**Customize** entry: `resources/configs/watchface.xml` exposes clock/date
colors, font types and accent colors (each accent maps to the nearest theme)
via `Application.WatchFaceConfig`. Choices preview live and are mirrored into
the app properties on Apply, so Garmin Connect and the watch share one source
of truth. Cancel discards the preview.

Garmin Connect settings (`resources/settings/`). These require a store/beta
install: Garmin Connect generates the form from the app listing, so a
sideloaded build has no settings UI and uses the values baked at build time.

| Setting | Values |
|---|---|
| Theme | Dark, Light, Neon, Solar |
| Quotes | up to 11 entries; overrides `quotes.txt` |
| Phrase interval | 30 s, 1 min, 5 min, 15 min, 1 h |
| Leading zero | on/off |
| Date format | long, numeric, weekday, short |
| Steps / distance | steps, km, miles |
| Font style | default, large, compact, mild numbers |
| Font type | system, Roboto, condensed, condensed bold, italic |
| Clock color | accent, white, cyan, amber |

## Assets

Row icons are the face's original 72 px PNGs in `resources/drawables/`; the
`small/` subdirectory holds the 16 px fallback copies (`Icon*Small`). The battery
meter is drawn (outline, nub, level fill), not a bitmap. Everything else is
drawn with the `Dc` API, so there are no generated assets to rebuild.

The launcher icon is authored once at 512 px in `art/launcher_icon_master.png`;
`tools/gen-icons.py` derives the native-size copies in `resources-launcher/`
(40/54/60/65/70 px), which `monkey.jungle` appends per device so no build
scales it.

## Build

Requires the Connect IQ SDK (9.1.0) and the developer key at `../developer_key`.
The manifest targets 43 products across the Forerunner, epix, fēnix 7/8/9 and
venu families (59 builds with size variants). Devices must be downloaded first:
`connect-iq-sdk-manager-cli device download -d <id> --include-fonts` (the CLI
stores them under `~/.Garmin/ConnectIQ/Devices`; on macOS link or copy them into
`~/Library/Application Support/Garmin/ConnectIQ/Devices` so `monkeyc` sees them).

```bash
./build.sh            # bin/CustomQuotesWF.prg for fr970 (default)
./build.sh fr965      # another device
./build.sh package    # release bin/CustomQuotesWF.iq for all products (-r)
./sim.sh fr970        # build, run in the simulator, save a window screenshot
monkeydo bin/CustomQuotesWF.prg fr970   # reload the current build in the sim
```

Store releases are documented step by step in [docs/PUBLISHING.md](docs/PUBLISHING.md):
release build, listing fields and assets, privacy policy text, beta testing and
the update flow.
