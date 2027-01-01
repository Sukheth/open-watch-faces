# Meridian

A split digital face: hours and minutes in tall block digits on either side of an orange centre line, with training status, date and four stats around them.

## Screenshots

![Meridian layout preview](screenshots/preview.png)

*Layout preview rendered from the face's own fonts and coordinates, with sample data. A simulator capture, including the always-on view, still needs to be added.*

## Compatible watches

<!-- watches:start -->
Version 0.1.0 · [release notes](https://github.com/Sukheth/open-watch-faces/releases/tag/meridian-v0.1.0) · [changelog](CHANGELOG.md)

| Watch | Download |
|---|---|
| Forerunner® 965 | [`meridian-0.1.0-fr965.prg`](https://github.com/Sukheth/open-watch-faces/releases/download/meridian-v0.1.0/meridian-0.1.0-fr965.prg) |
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

1. Find your watch under [Compatible watches](#compatible-watches) and download its file.
2. Connect the watch to a computer over USB and copy the file into the watch's `GARMIN/APPS` folder. The [main README](../../README.md#install-a-face) has the details.

To build it yourself instead, run `scripts/build.sh meridian` from the repository root; the files appear in `faces/meridian/bin/`.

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
