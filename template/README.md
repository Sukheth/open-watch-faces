# Template Face

One line that says what the face looks like and what makes it different.

## Screenshots

<!-- 1 to 3 simulator or device captures, saved as PNG in screenshots/.
     The first one is used in the repository gallery.
     On AMOLED watches, include one of the always-on view.

![Template Face](screenshots/main.png)
![Template Face always-on view](screenshots/always-on.png)
-->

## Compatible watches

<!-- Generated from manifest.xml. Edit the manifest, then run scripts/faces.py sync. -->
<!-- watches:start -->
- `fr965`
<!-- watches:end -->

## What it shows

<!-- Every data field on the face, and what appears when the watch has no data for it. -->

| Where | Data | When there is no data |
|---|---|---|
| Centre | Hours and minutes | always available |

## Install

- **Build it yourself:** from the repository root run `scripts/build.sh template-face`, then copy the `.prg` for your watch from `faces/template-face/bin/` to the `GARMIN/APPS` folder on the watch over USB.
- **Prebuilt:** download the `.prg` for your watch from the repository's [Releases](https://github.com/Sukheth/open-watch-faces/releases).
<!-- If you have published the face yourself, add: - **Connect IQ Store:** <link> -->

<!-- Add a "## Settings" section here only if the face has user options. -->

## Permissions

<!-- One row per permission in manifest.xml, or "None." -->

None.

## Credits and licences

- Code: MIT, see the repository [LICENSE](../../LICENSE).
- Author: <your name or handle>
- Fonts and images: <source and licence of each, or "system fonts only, no image assets">

<!-- Optional:
## Known limitations
-->
