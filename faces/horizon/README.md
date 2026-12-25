# Horizon

A digital face built around the day's sunlight: weather on top, a large time with an accent-coloured colon, and a curve showing where the sun is between sunrise and sunset. Three data fields and the accent colour are yours to choose.

## Screenshots

![Horizon layout preview](screenshots/preview.png)
![Horizon always-on view preview](screenshots/preview-always-on.png)
![Horizon with heart rate, steps and a blue accent on a smaller screen](screenshots/preview-custom.png)

*Layout previews rendered from the face's own fonts and coordinates, with sample data. Simulator captures still need to be added.*

## Compatible watches

<!-- watches:start -->
- epix™ Pro (Gen 2) 51mm / D2™ Mach 1 Pro / tactix® 7 – AMOLED Edition (`epix2pro51mm`)
- fēnix® 5 Plus (`fenix5plus`)
- fēnix® 5S Plus (`fenix5splus`)
- fēnix® 5X Plus (`fenix5xplus`)
- fēnix® 6 / 6 Solar / 6 Dual Power (`fenix6`)
- fēnix® 6 Pro / 6 Sapphire / 6 Pro Solar / 6 Pro Dual Power / quatix® 6 (`fenix6pro`)
- fēnix® 6S / 6S Solar / 6S Dual Power (`fenix6s`)
- fēnix® 6S Pro / 6S Sapphire / 6S Pro Solar / 6S Pro Dual Power (`fenix6spro`)
- fēnix® 6X Pro / 6X Sapphire / 6X Pro Solar / tactix® Delta Sapphire / Delta Solar / Delta Solar - Ballistics Edition / quatix® 6X / 6X Solar / 6X Dual Power (`fenix6xpro`)
- fēnix® 7 / quatix® 7 (`fenix7`)
- fēnix® 7 Pro (`fenix7pro`)
- fēnix® 7 Pro - Solar Edition (no Wi-Fi) (`fenix7pronowifi`)
- fēnix® 7S (`fenix7s`)
- fēnix® 7S Pro (`fenix7spro`)
- fēnix® 7X / tactix® 7 / quatix® 7X Solar / Enduro™ 2 (`fenix7x`)
- fēnix® 7X Pro (`fenix7xpro`)
- fēnix® 7X Pro - Solar Edition (no Wi-Fi) (`fenix7xpronowifi`)
- fēnix® 8 43mm (`fenix843mm`)
- fēnix® 8 47mm / 51mm / tactix® 8 47mm / 51mm / quatix® 8 47mm / 51mm (`fenix847mm`)
- fēnix® 8 Pro 47mm / 51mm / MicroLED / quatix® 8 Pro 47mm / 51mm (`fenix8pro47mm`)
- fēnix® 8 Solar 47mm (`fenix8solar47mm`)
- fēnix® 8 Solar 51mm / tactix® 8 Solar 51mm (`fenix8solar51mm`)
- fēnix® 9 43mm (`fenix943mm`)
- fēnix® 9 47mm / 51mm (`fenix947mm`)
- fēnix® 9 Pro 43mm (`fenix9pro43mm`)
- fēnix® 9 Pro 47mm (`fenix9pro47mm`)
- fēnix® 9 Pro 51mm (`fenix9pro51mm`)
- fēnix® 9 Pro Solar 47mm (`fenix9prosolar47mm`)
- fēnix® 9 Pro Solar 51mm (`fenix9prosolar51mm`)
- fēnix® E (`fenixe`)
- Forerunner® 965 (`fr965`)
- vívoactive® 3 Music (`vivoactive3m`)
- vívoactive® 4 (`vivoactive4`)
- vívoactive® 4S (`vivoactive4s`)
- vívoactive® 5 (`vivoactive5`)
- vívoactive® 6 (`vivoactive6`)
<!-- watches:end -->

These are the watches the face compiles for with strict type checking. It has not yet been run on any of them, in the simulator or on a device.

## What it shows

| Where | Data | When there is no data |
|---|---|---|
| Top left | Current weather as an icon (clear, partly cloudy, cloudy, fog, rain, snow, thunderstorm) | dim ring |
| Top right | Two field slots; by default temperature, and wind speed with direction | `--` |
| Centre | Hours and minutes, 12- or 24-hour following the watch setting | always available |
| Below the time | Day of week and month/day, then battery as five bars | always available |
| Graph | The sun's height from midnight to midnight. Daylight is in the accent colour and a dot marks the current time | grey curve for a 06:00 to 18:00 day |
| Bottom | One field slot; by default the time of the next sunset or sunrise | `--` |

Weather and sun times come from the watch's own weather data, which needs a recent sync with the phone. Temperature, wind, distance and altitude follow the watch's unit settings.

On AMOLED watches the always-on view shows only the time, in thin dim digits that move a few pixels every minute.

## Install

- **Build it yourself:** from the repository root run `scripts/build.sh horizon`, then copy the `.prg` for your watch from `faces/horizon/bin/` to the `GARMIN/APPS` folder on the watch over USB.
- **Prebuilt:** download `horizon-<watch>.prg` for your watch from the repository's [Releases](https://github.com/Sukheth/open-watch-faces/releases) and copy it to `GARMIN/APPS` the same way. The watch IDs are the ones in backticks under Compatible watches.

## Settings

Change these on the watch (hold the watch face, choose the face, then its settings) or, for a store install, in the Garmin Connect app. On the watch, selecting a setting steps to its next choice.

| Setting | Choices | Default |
|---|---|---|
| Top field 1 | Any field from the list below | Temperature |
| Top field 2 | Any field from the list below | Wind |
| Bottom field | Any field from the list below | Next sunrise or sunset |
| Accent colour | Orange, yellow, green, blue, red, white | Orange |

Fields: none, temperature, wind, next sunrise or sunset, heart rate, steps, calories, battery, humidity, chance of rain, feels-like temperature, floors climbed, distance, altitude.

## Permissions

None.

## Credits and licences

- Code: MIT, see the repository [LICENSE](../../LICENSE).
- Font: bitmap glyphs in the `resources*/fonts/` folders are rendered from [Rajdhani](https://fonts.google.com/specimen/Rajdhani) (Bold, SemiBold and Light) by Indian Type Foundry, used under the [SIL Open Font License 1.1](fonts-src/OFL.txt). Regenerate them with `fonts-src/build-fonts.sh`.
- Icons: drawn in code. The launcher icon is original and covered by the repository licence.

## Known limitations

- Not yet run in the simulator or on a watch, so memory use on older watches (fēnix 5 Plus and 6S series, vívoactive 3 Music) is unconfirmed.
- Round screens only.
- The vívoactive 3 Music has no sunrise and sunset data, so it shows the grey default curve.
- The date is always month/day, and the weather icon has no night variants.
- Field text is limited to the characters in the bitmap font: digits, A to Z and `: / - % . °`.
