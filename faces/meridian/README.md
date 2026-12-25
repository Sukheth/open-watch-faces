# Meridian

A split digital face: hours and minutes in tall block digits on either side of an orange centre line, with training status, date and four stats around them.

## Screenshots

![Meridian layout preview](screenshots/preview.png)

*Layout preview rendered from the face's own fonts and coordinates, with sample data. A simulator capture, including the always-on view, still needs to be added.*

## Compatible watches

<!-- watches:start -->
- Forerunner® 965 (`fr965`)
<!-- watches:end -->

The layout uses absolute pixel positions for 454×454 round screens.

## What it shows

| Where | Data | When there is no data |
|---|---|---|
| Top | Training status | `--` |
| Above the time | Day of week and month/day | always available |
| Centre | Hours and minutes, 12- or 24-hour following the watch setting | always available |
| Left of the line | Heart rate, running VO2 max | `--` |
| Right of the line | Calories, steps | `--` |
| Bottom | Battery percentage | always available |

In always-on mode the face shows only the time, as dim thin seven-segment digits that move a few pixels every minute to protect the screen.

## Install

- **Build it yourself:** from the repository root run `scripts/build.sh meridian`, then copy `faces/meridian/bin/meridian-fr965.prg` to the `GARMIN/APPS` folder on your watch over USB.
- **Prebuilt:** download `meridian-fr965.prg` from the repository's [Releases](https://github.com/Sukheth/open-watch-faces/releases) and copy it to `GARMIN/APPS` the same way.

## Permissions

| Permission | Why |
|---|---|
| `UserProfile` | Reads running VO2 max. |
| `ComplicationSubscriber` | Reads the training status complication. |

## Credits and licences

- Code: MIT, see the repository [LICENSE](../../LICENSE).
- Font: bitmap glyphs in `resources/fonts/` are rendered from [Squada One](https://fonts.google.com/specimen/Squada+One) by Admix Designs, used under the [SIL Open Font License 1.1](fonts-src/OFL.txt). "Squada" and "Squada One" are reserved font names, so the derived bitmaps are named `block_*`. Regenerate them with `fonts-src/build-fonts.sh`.
- Icons: drawn in code. The launcher icon is original and covered by the repository licence.

## Known limitations

- Only the Forerunner 965 is listed, because that is the only watch it has been built and laid out for.
- The date is always month/day.
