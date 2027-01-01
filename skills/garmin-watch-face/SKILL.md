---
name: garmin-watch-face
description: Build, port, debug and publish Garmin Connect IQ watch faces in Monkey C, including making one face work across many watch models. Use this whenever the user mentions a Garmin watch face, Connect IQ, Monkey C, monkeyc or monkeydo, a .prg or .iq file, a manifest.xml plus monkey.jungle project, adding support for more Garmin watches (Forerunner, fēnix, epix, Venu, vívoactive, Instinct, Enduro, MARQ and others), always-on or AMOLED burn-in rules, custom fonts or data fields on a watch face, watch face settings, or sideloading or store publishing, even if they never say "Connect IQ". Also use it when reviewing or fixing someone else's watch face.
---

# Garmin watch faces (Connect IQ, Monkey C)

A watch face is the most constrained Connect IQ app type: it takes no input, wakes once a minute, has around 64 to 128 KB of memory on most watches, and must look right on screens from 163 to 486 pixels across with two very different display technologies. Most mistakes come from treating it like a normal app. This skill gives the workflow and the hard limits; the reference files hold the detail.

Facts here come from the documentation bundled with Connect IQ SDK 9.2.0 and from building real faces with it; the device table was generated with SDK 9.3.1. Where something was not verified, it says so. When a detail matters and you have the SDK installed, check its local docs (`<sdk>/doc/`) instead of trusting memory: API levels and device lists change with every SDK release.

## Reference files

Read the one that matches what you are doing; you rarely need all of them.

| File | Read it when |
|---|---|
| `references/devices.md` | Choosing target watches, or you need a product id, screen size, colour depth or memory limit. Lists all 150 watch-face-capable devices by screen family, with display type and API level. |
| `references/compatibility.md` | Making one face work on several watches: relative layout, per-size fonts, AMOLED versus MIP, API-level guards, memory. |
| `references/watch-face-api.md` | Writing the face: lifecycle, always-on rules, where each piece of data comes from and which permission it needs, user settings. |
| `references/resources-and-fonts.md` | Manifest, jungle file, resource folders, custom bitmap fonts, bitmaps, strings, shared libraries (barrels). |
| `references/monkey-c.md` | Language rules and the strict type-checker errors you will actually hit, with fixes. |
| `references/build-test-publish.md` | Compiler flags, headless builds, the simulator, CI, sideloading, the store, the licence rules on fonts, brands and Garmin's files, and versions and releases. |

Bundled scripts (run them, no need to read them first):

- `scripts/devices.py installed` lists the watches you can build for on this machine, with display type, API level and memory. `scripts/devices.py manifest <manifest.xml>` checks a manifest against them.
- `scripts/gen_font.py` renders a subset of a TTF/OTF into the `.fnt` + `.png` bitmap font Connect IQ needs.
- `scripts/bmfont_preview.py` is a small library for rendering a layout preview when the simulator cannot run.

## Workflow

### 1. Orient

- **Find the SDK.** It is not on `PATH`. Its folder is in `current-sdk.cfg` under `~/Library/Application Support/Garmin/ConnectIQ/` (macOS), `~/.Garmin/ConnectIQ/` (Linux) or `%APPDATA%\Garmin\ConnectIQ\` (Windows). Java 11 or newer is required.
- **See what you can build.** Run `scripts/devices.py installed`. The compiler needs each watch's device files, which only Garmin's SDK Manager can download (it needs a Garmin login). A watch that is not installed cannot be built, so it cannot honestly be listed as supported. If the user wants a watch that is missing, tell them to add it in the SDK Manager.
- **Read the project's own rules.** In a multi-face repository look for `CONTRIBUTING.md`, a `template/` folder and scaffolding or check scripts, and use them instead of hand-rolling files. In the open-watch-faces repository that means `scripts/new-face.sh`, `scripts/build.sh`, and `scripts/faces.py sync` and `check`; each face also has a `CHANGELOG.md` that holds its version (step 8).

### 2. Decide what the face needs before choosing watches

Every data source sets a floor on API level and may need a permission, and those decide which watches you can support. List the data first, then look up each item in `references/watch-face-api.md`. For example weather needs API 3.2.0, sunrise and sunset 3.3.0, and complications such as training status 4.2.0.

Then choose targets from `references/devices.md` by screen family. Supporting a family costs layout and font work once; adding more watches inside a family you already support is nearly free.

### 3. Scaffold

A face is its own Connect IQ project: `manifest.xml`, `monkey.jungle`, `source/`, `resources/`. One build takes exactly one manifest, so several faces means several projects, not one app.

- Give the face a fresh app id: 32 lowercase hex characters (`uuidgen | tr 'A-Z' 'a-z' | tr -d '-'`). The id is the face's identity on the watch and in the store; reusing one makes two faces overwrite each other.
- `type="watchface"`, an `entry` class that extends `Application.AppBase`, a launcher icon, and `minApiLevel` set to the highest API level the code needs unguarded.
- A starter face is in `references/watch-face-api.md`.

### 4. Write the face

Draw everything in `onUpdate` with direct `dc` calls. Keep to these, each of which exists because of a platform limit:

- **Load fonts and bitmaps in `onLayout`, never in `onUpdate`.** Loading is slow and `onUpdate` runs on a tight power budget.
- **Positions as fractions of the screen** (`w * 415 / 1000`), not absolute pixels, unless you target a single screen size on purpose. This is what lets one layout serve every size.
- **Every reading can be null.** Steps, heart rate, weather and the rest are missing after a reboot or without a phone sync. Show a placeholder such as `--`; an unhandled null crashes the face.
- **Guard newer API members with `has`** when `minApiLevel` is below their level, for example `if (Weather has :getSunrise)`.
- **Two render paths on AMOLED watches.** Track sleep with `onEnterSleep`/`onExitSleep`. While asleep on a watch that needs burn-in protection, draw a sparse view: under 10% of the screen lit, thin strokes, dim colour, shifted a few pixels every minute. Without it, users who disable the wrist gesture see a blank screen, and the system blanks faces that break the rule. Details and code in `references/watch-face-api.md`.
- **Request only watch-face permissions**, and only the ones you use: `Background`, `Communications`, `ComplicationSubscriber`, `Positioning`, `UserProfile`. Anything else (`Sensor`, `SensorHistory`, `Ant`, `Fit` and so on) is refused for this app type.

For custom fonts and multi-size support, read `references/resources-and-fonts.md` and `references/compatibility.md` before you start, because they change how the resources folder is laid out.

### 5. Build for every listed watch, with strict type checking

```sh
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
export JAVA_TOOL_OPTIONS="-Djava.awt.headless=true"

# one-off: a signing key (any key works for the simulator and sideloading)
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt

"$SDK/bin/monkeyc" -f monkey.jungle -d fr965 -o bin/face-fr965.prg -y developer_key.der -l 3 -w
```

- Build once **per product** in the manifest. A face that compiles for one watch can fail on another, because resources and available APIs differ per device.
- `-l 3` is strict type checking. Treat it as the test suite: there is no other static check, and it catches the null-handling bugs that crash faces on the wrist.
- **The headless flag matters.** Without `-Djava.awt.headless=true` the compiler can hang forever, with no output, on a machine without a display session. In a sandbox where Java's temp folder is not writable, bitmap processing fails with "Can't create cache file!"; add `-Djava.io.tmpdir=<a writable folder>`.
- Never commit `bin/`, `.prg`, `.iq` or keys.

Compiler exit codes: 102 bad manifest, 103 device not found (not installed), 104 bad jungle, 105 type-checker error. `references/monkey-c.md` lists the type errors you are likely to see and their fixes.

### 6. Look at it

Compiling proves nothing about how the face looks.

- **With a desktop session:** start the simulator (`"$SDK/bin/connectiq"`), then `"$SDK/bin/monkeydo" bin/face-fr965.prg fr965`. Check each screen family, 12- and 24-hour time, missing data, and low-power mode. For AMOLED, the simulator's **View Screen Heat Map** command runs a day of always-on use in minutes. **Save Screenshot** captures the screen.
- **Without one** (remote shell, CI, sandbox): the simulator cannot start. Render a layout preview with `scripts/bmfont_preview.py` at the largest and smallest sizes you support, and look at the images. This catches overflow and collisions, which are the common multi-device failures.

### 7. Report what was and was not verified

Say plainly which of these happened: compiled for which watches, run in the simulator on which, run on a real device. A preview image is a rendered preview, not a screenshot; label it. List a watch as supported only at the level you verified, and say when support is compile-only. Users install these on hardware you cannot see, so an overstated claim becomes someone's blank watch.

### 8. Version the change

If the project versions its faces, record the change before you finish. In the open-watch-faces repository every change to a face, including adding a watch, puts a new entry with a new version number at the top of `faces/<name>/CHANGELOG.md`, followed by `scripts/faces.py sync` to point the generated download links at it. Publishing the release is the maintainer's step (`scripts/release.sh <face>`); do not publish one unless the user asks. Section 12 of `references/build-test-publish.md` has the rules.

## Limits to design within

| Limit | Value | Consequence |
|---|---|---|
| Update rate | Once a minute while asleep; once a second for about 10 seconds after a wrist gesture | No seconds hand or animation while asleep, except by partial updates on MIP watches. |
| Input | None | No buttons or touch (apart from complication presses on API 4.2+). Configuration goes through settings. |
| Sensors | No direct sensor, GPS or compass access | Use `ActivityMonitor`, `Activity.getActivityInfo()`, `Weather`, `UserProfile`, complications. |
| Memory | 64 KB on the oldest watches, 96 to 112 KB on fēnix 5 Plus/6-era, 128 KB on most current ones | Fonts and bitmaps count. Subset fonts; avoid large images. |
| AMOLED always-on | Under 10% of pixels lit (original Venu), under 10% luminance (Venu 2 and later); no pixel lit for more than 3 minutes on the original Venu | A separate sparse view that moves each minute. |
| Custom fonts | Bitmap only, one colour per font, only the glyphs you include | A missing glyph draws nothing. Sizes are fixed, so each screen size needs its own. |
| Colours | 65536 on AMOLED/LCD, 64, 14 or 8 on colour MIP, 2 on monochrome | On 64-colour MIP each channel is 00, 55, AA or FF; other values snap to the nearest. |

## Failures you will meet

| Symptom | Cause | Fix |
|---|---|---|
| `monkeyc` prints nothing and never returns | No display session | `JAVA_TOOL_OPTIONS=-Djava.awt.headless=true` |
| "Can't create cache file!" on a bitmap | Java temp folder not writable | `-Djava.io.tmpdir=<writable folder>` |
| Exit 103, device not found | Device files not installed | Install the watch in the SDK Manager, or drop it from the manifest |
| "Device 'x' does not support API Level 'y'" | The watch is older than `minApiLevel` | Drop the watch, or lower `minApiLevel` and guard newer calls with `has` |
| "Cannot find symbol ':toString' on type 'Null'" | Used a nullable member inside its own null test | Copy it to a local variable first, then test and use the local |
| "Passing 'PolyType<Double or Float>' as parameter of non-poly type 'Float'" | `Math.cos` and similar return Float or Double | Add `.toFloat()` |
| Text missing on the watch | Character not in the bitmap font | Add it to the glyph list and regenerate; remember there may be no lowercase |
| Text vertically off-centre | `TEXT_JUSTIFY_VCENTER` centres the font's line height, not the glyphs | Generate the font with line height fitted to its glyphs (`gen_font.py` does) |
| Fine on one watch, clipped on another | Absolute pixel layout | Fractions of screen size and per-family fonts |
| Screen blanks in always-on mode | Too many lit pixels, or static ones | Sparse, dim, shifting view when asleep |
| Settings do nothing after sideloading | Phone settings need a store or beta install | Provide an on-watch settings menu too |

## Before publishing anything

Garmin's rules and ordinary licence terms both apply, and they are easy to break by accident. Check `references/build-test-publish.md` before committing assets or pushing a face public. In short: use only fonts and images you may redistribute (SIL OFL fonts are fine; subscription-library and "free for personal use" fonts are not), do not copy another brand's name, logo or signature face design, do not commit Garmin's SDK or device files, and do not imply Garmin endorses the project.
