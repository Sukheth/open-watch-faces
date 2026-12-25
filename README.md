# Open Watch Faces

Community-built watch faces for Garmin watches, written in Monkey C with the Connect IQ SDK. Every face is open source, lives in its own folder, and can be installed, changed or used as a starting point for your own.

This is an independent community project. It is not affiliated with or endorsed by Garmin.

## Faces

<!-- faces:start -->
| Preview | Face | Works on |
|---|---|---|
| <a href="faces/horizon"><img src="faces/horizon/screenshots/preview.png" width="160" alt="Horizon"></a> | **[Horizon](faces/horizon)**<br>A digital face built around the day's sunlight: weather on top, a large time with an accent-coloured colon, and a curve showing where the sun is between sunrise and sunset. Three data fields and the accent colour are yours to choose. | epix™ Pro (Gen 2) 51mm / D2™ Mach 1 Pro / tactix® 7 – AMOLED Edition, fēnix® 5 Plus, fēnix® 5S Plus, fēnix® 5X Plus, fēnix® 6 / 6 Solar / 6 Dual Power, fēnix® 6 Pro / 6 Sapphire / 6 Pro Solar / 6 Pro Dual Power / quatix® 6, fēnix® 6S / 6S Solar / 6S Dual Power, fēnix® 6S Pro / 6S Sapphire / 6S Pro Solar / 6S Pro Dual Power, fēnix® 6X Pro / 6X Sapphire / 6X Pro Solar / tactix® Delta Sapphire / Delta Solar / Delta Solar - Ballistics Edition / quatix® 6X / 6X Solar / 6X Dual Power, fēnix® 7 / quatix® 7, fēnix® 7 Pro, fēnix® 7 Pro - Solar Edition (no Wi-Fi), fēnix® 7S, fēnix® 7S Pro, fēnix® 7X / tactix® 7 / quatix® 7X Solar / Enduro™ 2, fēnix® 7X Pro, fēnix® 7X Pro - Solar Edition (no Wi-Fi), fēnix® 8 43mm, fēnix® 8 47mm / 51mm / tactix® 8 47mm / 51mm / quatix® 8 47mm / 51mm, fēnix® 8 Pro 47mm / 51mm / MicroLED / quatix® 8 Pro 47mm / 51mm, fēnix® 8 Solar 47mm, fēnix® 8 Solar 51mm / tactix® 8 Solar 51mm, fēnix® 9 43mm, fēnix® 9 47mm / 51mm, fēnix® 9 Pro 43mm, fēnix® 9 Pro 47mm, fēnix® 9 Pro 51mm, fēnix® 9 Pro Solar 47mm, fēnix® 9 Pro Solar 51mm, fēnix® E, Forerunner® 965, vívoactive® 3 Music, vívoactive® 4, vívoactive® 4S, vívoactive® 5, vívoactive® 6 |
| <a href="faces/meridian"><img src="faces/meridian/screenshots/preview.png" width="160" alt="Meridian"></a> | **[Meridian](faces/meridian)**<br>A split digital face: hours and minutes in tall block digits on either side of an orange centre line, with training status, date and four stats around them. | Forerunner® 965 |
<!-- faces:end -->

## Install a face

Each face's README lists the watches it supports.

1. Get the `.prg` file for your watch model: download it from [Releases](https://github.com/Sukheth/open-watch-faces/releases), or build it yourself (see below).
2. Connect the watch to a computer over USB. On macOS, recent watches need an MTP file-transfer app such as OpenMTP to show up as a drive.
3. Copy the `.prg` into the `GARMIN/APPS` folder on the watch and disconnect.
4. Pick the face from the watch's watch-face menu.

Some faces are also on the Connect IQ Store, published by their authors. When that is the case, the face's README links to it.

## Build a face

You need Java 11 or newer and the Connect IQ SDK, installed with Garmin's [SDK Manager](https://developer.garmin.com/connect-iq/sdk/) along with the device files for the watches you want to build for.

```sh
scripts/build.sh meridian          # one face, every watch it lists
scripts/build.sh meridian fr965    # one face, one watch
scripts/build.sh                   # every face and the template
```

Output goes to `faces/<face>/bin/<face>-<watch>.prg`. The script creates a local signing key on first use, which is fine for the simulator and for sideloading.

To try a build in the simulator:

```sh
connectiq                                              # start the simulator
monkeydo faces/meridian/bin/meridian-fr965.prg fr965   # run the face in it
```

## Add your own face

```sh
scripts/new-face.sh night-owl "Night Owl"
```

That copies `template/` to `faces/night-owl/` with a fresh app ID. Design the face, add screenshots, fill in its README and open a pull request. [CONTRIBUTING.md](CONTRIBUTING.md) has the full list of what a face needs.

## Repository layout

```
faces/<face>/     one self-contained Connect IQ project per watch face
barrels/common/   FaceKit, an optional shared library (data readings, always-on helpers)
template/         starter face copied by scripts/new-face.sh
scripts/          build, scaffolding, font generation and checks
skills/           an agent skill for building watch faces (see skills/README.md)
```

## Licence

Code is released under the [MIT licence](LICENSE). Fonts and images inside a face keep their own licences, listed in that face's README.

Garmin and Connect IQ are trademarks of Garmin Ltd. or its subsidiaries, used here only to say what the faces run on.
