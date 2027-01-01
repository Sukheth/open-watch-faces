# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

An open-source collection of Garmin Connect IQ **watch faces** written in Monkey C (GitHub: `Sukheth/open-watch-faces`). Each face is an independent Connect IQ project under `faces/`. There are no unit tests; the checks are the strict-typecheck build and `scripts/faces.py check`.

## Commands

```sh
scripts/build.sh                   # build every face and the template, strict typecheck (-l 3)
scripts/build.sh meridian          # one face, every watch in its manifest
scripts/build.sh meridian fr965    # one face, one watch
scripts/faces.py check             # manifest/README/gallery checks (what CI's first job runs)
scripts/faces.py sync              # regenerate each face's download table, the root README gallery and WATCHES.md
scripts/release.sh <face> [--dry-run]         # build every watch and publish release <face>-v<version>
scripts/new-face.sh <name> ["Display Name"]   # scaffold faces/<name>/ from template/
faces/meridian/fonts-src/build-fonts.sh       # regenerate Meridian's bitmap fonts (needs Pillow)
```

`scripts/build.sh` finds the SDK from the SDK Manager's `current-sdk.cfg` (or `CIQ_SDK_HOME`), and signs with `CIQ_DEVELOPER_KEY` or a key it generates in `.keys/`. Output is `faces/<face>/bin/<face>-<watch>.prg`. Only watches whose device files are installed locally can be built.

Running in the simulator needs a GUI session: `connectiq`, then `monkeydo <prg> <watch>`. Both are in the SDK's `bin/`, which is not on `PATH`.

**Headless and sandboxed builds:** `monkeyc` hangs without a display unless Java runs headless; `build.sh` sets `-Djava.awt.headless=true` for that reason. In a sandbox where the default Java temp folder is not writable, bitmap processing fails with "Can't create cache file!"; prefix the command with `JAVA_TOOL_OPTIONS="-Djava.io.tmpdir=$TMPDIR"`.

## Architecture

- **`faces/<name>/`** is one Connect IQ project: `manifest.xml` (own app ID, products, permissions), `monkey.jungle`, `source/`, `resources/`, `README.md`, `screenshots/`. A build takes exactly one manifest, which is why faces are separate projects rather than one app.
- **`barrels/common/`** is FaceKit, a Monkey Barrel linked by source through each face's jungle (`base.barrelPath = ../../barrels/common/monkey.jungle`) and declared in the face's manifest (`<iq:depends name="FaceKit" .../>`). Sub-modules are opt-in by annotation (`base.FaceKit.annotations = Data;AlwaysOn`). A new sub-module needs its annotation added to the barrel's `manifest.xml`. The barrel lists no products and no permissions, so keep permission-dependent code in faces.
- **`template/`** is a buildable starter face. `scripts/new-face.sh` copies it and rewrites `TemplateFace`, `Template Face`, `template-face`, the app ID and the barrel path (`../barrels` becomes `../../barrels`). Keep those tokens intact when editing the template.
- **Generated files:** the download table between `<!-- watches:start/end -->` in each face README, the gallery between `<!-- faces:start/end -->` in the root README, and all of `WATCHES.md` are written by `scripts/faces.py sync`. `check` fails if they are stale, so run `sync` after changing a manifest, a changelog version, a face title/description or a first screenshot. Never edit them by hand.
- **Versions and releases:** each face is versioned on its own. The first `## x.y.z` heading in `faces/<name>/CHANGELOG.md` is its current version; any change to a face adds a new entry. `scripts/release.sh <face>` publishes release `<face>-v<version>` with files named `<face>-<version>-<watch>.prg`, from `origin/main` only. Published releases are never edited. The repository URL used in download links is `REPO_URL` in `scripts/faces.py`.
- **CI** (`.github/workflows/ci.yml`): `check` always runs. `build` needs Garmin's SDK and device files, which cannot be redistributed, so it downloads them with repository secrets and stores only `Sdks/`, `Devices/` and `current-sdk.cfg` in the Actions cache (never the whole folder, which holds the login token). Fork pull requests build only on a cache hit.

## Agent skill

`skills/garmin-watch-face/` is a self-contained skill that teaches an agent to build Connect IQ watch faces (workflow, device table, compatibility, API, resources, build and publishing rules). It is kept outside `.claude/`, which this repository ignores; install it by copying the folder into `~/.claude/skills/` or a project's `.claude/skills/`.

- `references/devices.md` is generated: `skills/garmin-watch-face/scripts/devices.py reference --out skills/garmin-watch-face/references/devices.md` after an SDK update.
- `skills/garmin-watch-face/scripts/gen_font.py` is a copy of `scripts/gen_font.py` so the skill works on its own; change both together.
- When a platform fact in `CONTRIBUTING.md` changes, update the skill's references too.

## Rules a face must meet

`CONTRIBUTING.md` is the source of truth. The ones that are easy to break:

- Faces render by direct `dc` calls in `onUpdate`; load fonts and bitmaps in `onLayout` only.
- AMOLED faces need an always-on path (`onEnterSleep`/`onExitSleep` flag): under 10% of pixels lit, shifted each minute via `FaceKit.AlwaysOn.shift(minute)`. A change to how time is drawn usually has to be made in both the awake and always-on paths.
- Watch faces may only request `Background`, `Communications`, `ComplicationSubscriber`, `Positioning`, `UserProfile`.
- Every face has a unique manifest `id`; never copy one.
- The face README follows the fixed section order in `CONTRIBUTING.md`, with 1 to 3 screenshots.
- Every face has a `CHANGELOG.md`, and every change to a face bumps its version there.
- Only openly licensed fonts and images, with the licence kept in the face folder. No other brands' names or designs.

## Meridian specifics

- Layout is absolute pixels for 454×454 screens; only X is derived from the screen centre. Supporting another resolution means reworking the coordinates.
- The four bitmap fonts (`Rez.Fonts.Big/Med/Small/Tiny`) contain only the glyphs listed in `fonts-src/build-fonts.sh` (digits; digits, A-Z and `:/-%` space; `V O 2`). There is no lowercase, so strings are upper-cased before drawing. To draw a new character, add it there and regenerate.
- `scripts/gen_font.py` fits line height to the chosen glyphs, so `TEXT_JUSTIFY_VCENTER` centres the visible glyphs.
- `screenshots/preview.png` is a rendered layout preview, not a simulator capture.

## Local-only files

`legacy/` (git-ignored, may exist locally) holds old build output and font files that are not licensed for redistribution. Never commit or publish anything from it.
