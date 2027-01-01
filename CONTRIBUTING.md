# Contributing a watch face

Thanks for adding a face. This page lists what every face needs and why. CI checks the parts marked **(checked)**; the rest are on the pull-request checklist.

## Quick start

1. Install the Connect IQ SDK and the device files for your target watches with Garmin's [SDK Manager](https://developer.garmin.com/connect-iq/sdk/). You need Java 11 or newer.
2. Fork the repository and create your face:
   ```sh
   scripts/new-face.sh night-owl "Night Owl"
   ```
3. Design it in `faces/night-owl/source/`, and list the watches you support in `faces/night-owl/manifest.xml`.
4. Build and run it:
   ```sh
   scripts/build.sh night-owl
   connectiq
   monkeydo faces/night-owl/bin/night-owl-fr965.prg fr965
   ```
5. Add screenshots, fill in the face's README, then:
   ```sh
   scripts/faces.py sync     # regenerates the download table, the gallery and WATCHES.md
   scripts/faces.py check    # the same checks CI runs
   ```
6. Open a pull request.

## What every face needs

### Structure

- **One folder (checked).** Everything lives in `faces/<name>/`: `manifest.xml`, `monkey.jungle`, `source/`, `resources/`, `README.md`, `CHANGELOG.md`, `screenshots/`. The folder name is lowercase letters, digits and hyphens.
- **Its own app ID (checked).** The `id` in `manifest.xml` is the face's identity on watches and in the store. `scripts/new-face.sh` generates one; never copy it from another face.
- **Stay in your folder.** A pull request for a face changes only that face's folder, plus the two generated files (`WATCHES.md` and the gallery in the root README). Changes to `barrels/common/` or `scripts/` go in a separate pull request.
- **A version for every change (checked).** `CHANGELOG.md` starts with the current version, for example `## 0.2.0`, followed by what changed. Any change to a face adds a new entry at the top; see [Versions and releases](#versions-and-releases).
- **No build output or keys.** `bin/`, `.prg`, `.iq` and signing keys are ignored by git; keep it that way.

### Code

- **Builds with strict type checking (checked when CI has device files).** `scripts/build.sh <name>` compiles with `-l 3` for every watch in the manifest and must pass.
- **Watch-face permissions only (checked).** Garmin allows watch faces `Background`, `Communications`, `ComplicationSubscriber`, `Positioning` and `UserProfile`. Request only the ones the face uses.
- **Load resources once.** Load fonts and bitmaps in `onLayout`, never in `onUpdate`.
- **Handle missing data.** Steps, heart rate and similar readings can be null. Show a placeholder such as `--` instead of crashing. `FaceKit.Data` does this for common readings.
- **Garmin's naming conventions.** Classes and modules in `UpperCamel`, functions and variables in `lowerCamel`, private members as `_lowerCamel`, one class per file, four-space indents.

### Always-on mode (AMOLED watches)

If the face supports any AMOLED watch, it needs a low-power view, because many users disable the wrist gesture and would otherwise see a blank screen. In `onUpdate`, when the watch is asleep:

- light less than 10% of the screen (dim colours, thin strokes, time only);
- avoid large white or blue areas;
- move everything a few pixels each minute so no pixel stays lit. `FaceKit.AlwaysOn.shift(minute)` returns an offset for this.

The simulator can test this: its **View Screen Heat Map** command (File menu) simulates a day of always-on use in a few minutes.

### Honest device list

List a watch in `manifest.xml` only if you have run the face on it, in the simulator or on the device. A face that compiles for a watch can still be clipped or unreadable on it. Positions written as fractions of the screen size (as in the template) carry over to more watches than absolute pixels do.

### Assets and names

- **Fonts and images you have rights to.** Use your own work or openly licensed assets, for example fonts under the SIL Open Font License. Keep the licence text in the face folder and name the source and licence in the README. Fonts from subscription libraries and most "free for personal use" fonts cannot be redistributed and will not be accepted.
- **Generate bitmap fonts reproducibly.** `scripts/gen_font.py` renders a subset of a font file into the `.fnt` and `.png` pair Connect IQ needs. Keep the source font, its licence and the command you ran in the face folder (`faces/meridian/fonts-src/` is an example).
- **No other brands.** Do not use another company's name, logo or signature design, and do not recreate another product's watch face. Garmin's store rules require that you own or have a licence for everything in the app, and so do we.

### README

Each face's README is its landing page. Use these sections, in this order **(checked)**:

| Section | Contents |
|---|---|
| `# Name` and a one-line description | What the face looks like and what makes it different. |
| `## Screenshots` | 1 to 3 PNG captures from the simulator or a device, stored in `screenshots/`. The first is used in the gallery. On AMOLED watches, include the always-on view. |
| `## Compatible watches` | A download table, one row per watch, generated from the manifest and the changelog by `scripts/faces.py sync`. Do not edit by hand. |
| `## What it shows` | Every data field, and what appears when there is no data. |
| `## Install` | The two install steps and the build command, as in the template; the Connect IQ Store link if you have published it. |
| `## Settings` | Only if the face has user options. |
| `## Permissions` | Each permission in the manifest and why it is needed, or "None." |
| `## Credits and licences` | Author, and the source and licence of every font and image. |
| `## Known limitations` | Optional. |

To capture a screenshot, run the face in the simulator and use its **Save Screenshot** menu command.

## Versions and releases

Each face is versioned and released on its own.

- **The version lives in `CHANGELOG.md`.** Its first entry is the current version. Bump the first number for a redesign or a change that resets users' settings, the second for new features or newly supported watches, and the third for fixes. Start at `0.1.0`; a face moves to `1.0.0` once it has been confirmed on a real watch.
- **Contributors bump, maintainers release.** In your pull request, add the changelog entry and run `scripts/faces.py sync`, which points the download table at the new version. After the merge, a maintainer runs:
  ```sh
  scripts/release.sh night-owl
  ```
  It rebuilds the face for every watch in its manifest and publishes them as release `night-owl-v<version>`, with files named `night-owl-<version>-<watch>.prg` and the changelog entry as the notes. `--dry-run` builds and stages the files without publishing.
- **Releases are never edited.** To change anything, including adding a watch, add a new version. Older versions stay on the Releases page.

The download links go live when the maintainer publishes the release, so they can be dead for a short time after a merge.

## Licensing of contributions

By opening a pull request you agree that your code is released under the repository's [MIT licence](LICENSE), and that any fonts or images you add may be redistributed under the licence you name in the face's README.

## Publishing to the Connect IQ Store

Publishing is optional and is done by you, under your own Garmin developer account. This repository never publishes on anyone's behalf.

- Keep your own signing key. Garmin requires updates to an app to be signed with the same key as the original upload, so do not use the key that `scripts/build.sh` generates.
- Export the store package with `monkeyc -e -f faces/<name>/monkey.jungle -o <name>.iq -y <your-key.der>`.
- If you publish a face you did not write, give it a new app ID and credit the original author as its licence requires.

## Shared library

`barrels/common/` holds FaceKit, a small Monkey Barrel with two parts: `FaceKit.Data` (formatted readings with a `--` fallback) and `FaceKit.AlwaysOn` (burn-in helpers). Using it is optional. To leave it out, remove the `barrelPath` and `annotations` lines from the face's `monkey.jungle` and the `<iq:depends>` entry from its manifest.

## Maintainers: setting up CI builds

Garmin's device files can only be downloaded with a Garmin account, and its developer agreement does not allow redistributing them, so the build job downloads them itself and keeps them in the GitHub Actions cache.

1. On your own machine, install [connect-iq-sdk-manager-cli](https://github.com/lindell/connect-iq-sdk-manager-cli) and run `connect-iq-sdk-manager agreement view`. Read the agreement and note the hash it prints.
2. In the repository settings, add:
   - secrets `GARMIN_USERNAME` and `GARMIN_PASSWORD`;
   - variable `CIQ_AGREEMENT_HASH` with the hash from step 1.
3. Run the **CI** workflow on `main`. It downloads the SDK and the device files for every watch in the manifests and saves them to the cache.

Pull requests from forks cannot read secrets. They build when the cache already holds the device files they need, and otherwise skip the build with a warning; a maintainer then builds the branch locally before merging. The README and manifest checks always run.
