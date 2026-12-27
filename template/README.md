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

<!-- Generated: a download table with one row per watch in manifest.xml, linked to the
     current version in CHANGELOG.md. Edit those files, then run scripts/faces.py sync. -->
<!-- watches:start -->
<!-- watches:end -->

## What it shows

<!-- Every data field on the face, and what appears when the watch has no data for it. -->

| Where | Data | When there is no data |
|---|---|---|
| Centre | Hours and minutes | always available |

## Install

1. Find your watch under [Compatible watches](#compatible-watches) and download its file.
2. Connect the watch to a computer over USB and copy the file into the watch's `GARMIN/APPS` folder. The [main README](../../README.md#install-a-face) has the details.

To build it yourself instead, run `scripts/build.sh template-face` from the repository root; the files appear in `faces/template-face/bin/`.
<!-- If you have published the face yourself, add: You can also install it from the Connect IQ Store: <link> -->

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
