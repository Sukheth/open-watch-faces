# Open Watch Faces

Community-built watch faces for Garmin watches, written in Monkey C with the Connect IQ SDK. Every face is open source, lives in its own folder, and can be installed, changed or used as a starting point for your own.

This is an independent community project. It is not affiliated with or endorsed by Garmin.

**Looking for a face for your watch? Go to [Find your watch](WATCHES.md):** every supported watch, with the faces available for it and a direct download for each.

## Faces

<!-- faces:start -->
| Preview | Face | Latest version | Watches |
|---|---|---|---|
| <a href="faces/horizon"><img src="faces/horizon/screenshots/preview.png" width="160" alt="Horizon"></a> | **[Horizon](faces/horizon)**<br>A digital face built around the day's sunlight: weather on top, a large time with an accent-coloured colon, and a curve showing where the sun is between sunrise and sunset. Three data fields and the accent colour are yours to choose. | [0.2.0](https://github.com/Sukheth/open-watch-faces/releases/tag/horizon-v0.2.0) | [110](faces/horizon#compatible-watches) |
| <a href="faces/meridian"><img src="faces/meridian/screenshots/preview.png" width="160" alt="Meridian"></a> | **[Meridian](faces/meridian)**<br>A split digital face: hours and minutes in tall block digits on either side of an orange centre line, with training status, date and four stats around them. | [0.1.0](https://github.com/Sukheth/open-watch-faces/releases/tag/meridian-v0.1.0) | [1](faces/meridian#compatible-watches) |
<!-- faces:end -->

## Install a face

1. Open [Find your watch](WATCHES.md), find your model and download the file for the face you want. Each face's own page has the same downloads, plus screenshots and details.
2. Connect the watch to a computer over USB. On macOS, recent watches need an MTP file-transfer app such as OpenMTP to show up as a drive.
3. Copy the downloaded `.prg` file into the `GARMIN/APPS` folder on the watch and disconnect.
4. Pick the face from the watch's watch-face menu.

Some faces are also on the Connect IQ Store, published by their authors. When that is the case, the face's page links to it.

## Versions

Each face has its own version number and its own releases, so an update to one face never touches another.

- A face's version and history are in its `CHANGELOG.md`.
- Each version is published as a release named after the face, for example `horizon-v0.2.0`, with one file per watch named `<face>-<version>-<watch>.prg`.
- The download links on this site always point to the latest version. Older versions stay on the [Releases](https://github.com/Sukheth/open-watch-faces/releases) page.
- Versions below 1.0 have not yet been confirmed on a real watch.

## Build a face yourself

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
faces/<face>/     one self-contained watch face: code, resources, README, CHANGELOG
barrels/common/   FaceKit, an optional shared library (data readings, always-on helpers)
template/         starter face copied by scripts/new-face.sh
scripts/          build, new face, release, font generation and checks
skills/           an agent skill for building watch faces (see skills/README.md)
WATCHES.md        generated index of every watch and the faces available for it
```

## Licence

Code is released under the [MIT licence](LICENSE). Fonts and images inside a face keep their own licences, listed in that face's README.

Garmin and Connect IQ are trademarks of Garmin Ltd. or its subsidiaries, used here only to say what the faces run on.
