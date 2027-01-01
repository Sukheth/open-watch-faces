# Build, test, publish, and the rules around them

Contents:

1. Toolchain
2. Compiling
3. Headless and sandboxed builds
4. Signing keys
5. The simulator
6. Checking a face without the simulator
7. Unit tests
8. Installing on a watch (sideloading)
9. Continuous integration
10. Publishing to the Connect IQ Store
11. Licence and policy rules

## 1. Toolchain

- **Java 11 or newer** on `PATH`.
- **Connect IQ SDK**, installed and selected with Garmin's SDK Manager (a desktop app that needs a Garmin account). The active SDK's folder is written to `current-sdk.cfg`:
  - macOS: `~/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg`
  - Linux: `~/.Garmin/ConnectIQ/current-sdk.cfg`
  - Windows: `%APPDATA%\Garmin\ConnectIQ\current-sdk.cfg`
- **Device files**, one folder per watch under `Devices/` beside that file, also downloaded through the SDK Manager. The compiler refuses a product whose folder is missing (exit 103).

The SDK's `bin/` is not on `PATH` by default:

```sh
SDK="$(cat "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg")"
export PATH="$PATH:${SDK%/}/bin"
```

Tools in `bin/`: `monkeyc` (compiler), `monkeydo` (push a build to the simulator), `connectiq` (start the simulator), `barrelbuild` and `barreltest` (libraries), `monkeydoc`, `monkeygraph`, `era` (crash report viewer). Useful files: `default.jungle` (the implicit build configuration), `templates/` (project templates), `resources.xsd` (resource schema). Documentation is in `doc/`, samples in `samples/`.

The official editor integration is the Monkey C extension for Visual Studio Code; everything it does goes through these tools.

## 2. Compiling

```sh
monkeyc -f monkey.jungle -d fr965 -o bin/face-fr965.prg -y developer_key.der -l 3 -w
```

| Flag | Meaning |
|---|---|
| `-f`, `--jungles` | Jungle file(s). Required. Separate several with `;` or `:`. |
| `-d`, `--device` | Product id to build for. Required for a `.prg`. |
| `-o`, `--output` | Output file. Required. |
| `-y`, `--private-key` | Signing key (`.der`). Required. |
| `-l`, `--typecheck` | 0 off, 1 gradual, 2 informative, 3 strict. Use 3. |
| `-w`, `--warn` | Show warnings (off by default). |
| `-r`, `--release` | Strip debug information. Use for anything you install or publish. |
| `-O`, `--optimization` | 0 to 3, plus `p` (performance) or `z` (code size). Default 1 in debug, 2 in release. |
| `-e`, `--package-app` | Build the `.iq` store package with every product in the manifest. No `-d`. |
| `-t`, `--unit-test` | Include `(:test)` functions. |
| `-k`, `--profile` | Include profiler information. |
| `-g`, `--debug` | Print debug output. |

A `.prg` is for one watch. Build once per product in the manifest:

```sh
for device in $(grep -o '<iq:product id="[^"]*"' manifest.xml | sed 's/.*id="//; s/"$//'); do
    monkeyc -f monkey.jungle -d "$device" -o "bin/face-$device.prg" -y developer_key.der -l 3 -w || failed="$failed $device"
done
[ -z "$failed" ] || { echo "FAILED:$failed"; exit 1; }
```

In zsh, write `"${var}:suffix"` with braces: `$var:r` and similar are modifiers and silently mangle the value.

Exit codes: 0 success; 100 general error; 101 bad parameters; 102 bad manifest; 103 device not found; 104 bad jungle; 105 type-checker error; 200 to 207 packaging errors.

Warnings worth knowing:

- "The launcher icon (WxH) isn't compatible with the specified launcher icon size": harmless, the icon is rescaled.
- Anything about a missing resource or symbol for one product means that product is really broken.

Each build takes roughly 5 to 15 seconds, so a 40-watch manifest takes several minutes. Build a few representative products while iterating (the oldest API level, the smallest screen, one AMOLED) and all of them before finishing.

## 3. Headless and sandboxed builds

Two failures look mysterious and have simple fixes:

- **The compiler hangs with no output.** It uses Java's window toolkit for image processing and waits forever when there is no display session (CI runners, SSH, sandboxes). Set `JAVA_TOOL_OPTIONS=-Djava.awt.headless=true`.
- **"Unable to process 'bitmap' resources: Can't create cache file!"**, usually followed by a misleading "A bitmap resource matching the provided launcher icon can't be found." Java's temp folder is not writable. Add `-Djava.io.tmpdir=<writable folder>`.

```sh
export JAVA_TOOL_OPTIONS="-Djava.awt.headless=true -Djava.io.tmpdir=${TMPDIR:-/tmp}"
```

Set the headless flag in every build script; it costs nothing where a display exists.

## 4. Signing keys

Every build is signed. Generate a key with OpenSSL, as Garmin documents:

```sh
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
```

- Any key works for the simulator and for sideloading, so a build script can generate one on first use.
- For the store, the key is part of the app's identity: "You will need to use the same key to sign updates to an existing app on the store." Whoever publishes keeps their own key safe and backed up.
- Never commit a key. Ignore `*.der`, `*.pem` and wherever the script puts them.

## 5. The simulator

Needs a desktop session.

```sh
connectiq                                   # start the simulator
monkeydo bin/face-fr965.prg fr965           # load a build into it as that watch
```

What to check there:

- Each screen family you support, at least the smallest and largest.
- 12- and 24-hour time (Settings menu), and a language other than English if you use day or month names.
- Low-power mode (Settings > Low Power Mode) to see what `onEnterSleep` produces, and always-on for AMOLED devices.
- **View Screen Heat Map** (File menu; AMOLED devices only): simulates 24 hours of always-on use in minutes and shows burn-in violations.
- Missing data: the simulator lets you set activity-monitor values, heart rate, battery and weather. Clear them and confirm placeholders appear.
- Memory: the simulator's memory viewer shows current and peak use against the limit. This is the only real memory measurement.
- App settings: the simulator has an app-settings editor for testing `properties.xml` and `settings.xml`.
- **Save Screenshot** captures the screen for a README.

Menu names other than Save Screenshot and View Screen Heat Map are from general knowledge of the simulator, not checked against this SDK version.

## 6. Checking a face without the simulator

In a remote shell, CI job or sandbox the simulator cannot open a window. You can still catch the most common multi-device failures, which are layout failures:

1. Write a short Python script that repeats the face's drawing calls using `scripts/bmfont_preview.py` (same coordinates, same fonts' `.fnt` files, sample data).
2. Render the largest and smallest screens you support, the always-on view, and one case with long values (`"12:59"`, five-digit steps, the longest day name).
3. Look at the images. Check for text overflowing the round edge, rows colliding, and vertical centring.
4. For the always-on view, `Canvas.lit_fraction()` should be under 0.10.

Keep the preview script out of the face's source; it is a throwaway mirror, and it drifts if maintained. Be explicit about its status: a preview shows layout, not behaviour. It cannot show a crash from a null value, a missing permission, or memory exhaustion. Label preview images as rendered previews and replace them with real captures when someone can run the simulator.

## 7. Unit tests

Connect IQ's test framework ("Run No Evil") runs only inside the simulator:

```sh
monkeyc -f monkey.jungle -d fr965 -o bin/test.prg -y developer_key.der -t
connectiq
monkeydo bin/test.prg fr965 -t              # or: -t testFunctionName
```

Tests are functions annotated `(:test)` that take a `Test.Logger` and return true or false (see `monkey-c.md`). Test code is stripped from normal builds. `Test.assert` and the other `Test.assert*` functions also work in normal code when run in the simulator, and are removed from release builds.

A watch face is mostly drawing, so unit tests pay off mainly for pure logic: formatting, unit conversion, layout maths. Put that logic in functions that take plain values.

## 8. Installing on a watch (sideloading)

1. Build a release `.prg` for the exact product id of the watch: `monkeyc ... -d <id> -r`.
2. Connect the watch by USB. On macOS, newer watches use MTP and need a file-transfer app (for example OpenMTP) to appear as a drive.
3. Copy the `.prg` into `GARMIN/APPS/` on the watch, then disconnect.
4. Choose the face from the watch's watch-face menu.

Notes:

- A `.prg` built for a different product will not load.
- Sideloaded faces do not update themselves, and phone-app settings generally do not reach them (see settings in `watch-face-api.md`).
- If the face crashes, it quits or shows an 'IQ!' icon, and the watch writes or updates `GARMIN/APPS/LOGS/CIQ_LOG.YAML` with the error and stack. Ask the user for that file when debugging a face you cannot run.
- `System.println` output on a watch goes to `GARMIN/APPS/LOGS/<PRG NAME>.TXT`, but only if that file already exists: create an empty one named after the `.prg` to turn logging on.
- For crashes in a published face, the SDK's `era` tool retrieves aggregated crash reports from Garmin for up to 30 days; it needs a developer login.

## 9. Continuous integration

The obstacle is Garmin's files, not the build:

- SDK zips can be downloaded without a login (they are listed in `https://developer.garmin.com/downloads/connect-iq/sdks/sdks.json`).
- **Device files need a Garmin login**, and no official headless downloader exists.
- Garmin's developer agreement forbids redistributing the SDK or device files (section 11), so committing them or baking them into a public Docker image is not an option. Several community actions and images do exactly that; using them means relying on someone else's breach.

A workable design:

1. A job with repository secrets (`GARMIN_USERNAME`, `GARMIN_PASSWORD`) downloads the SDK and the device files with the open-source `connect-iq-sdk-manager-cli` (github.com/lindell/connect-iq-sdk-manager-cli):

```sh
connect-iq-sdk-manager agreement accept --agreement-hash="$CIQ_AGREEMENT_HASH"   # hash from `agreement view`, read by a human first
connect-iq-sdk-manager login                                                      # reads GARMIN_USERNAME / GARMIN_PASSWORD
connect-iq-sdk-manager sdk set "^9.2.0"
connect-iq-sdk-manager device download --device="fr965,fenix7"                    # or --manifest=path/to/manifest.xml
```

   It writes to the same `~/.Garmin/ConnectIQ/` layout as the official manager, including `current-sdk.cfg`.
2. Save `Sdks/`, `Devices/` and `current-sdk.cfg` to the CI cache, keyed on the SDK version and the set of product ids. **Do not cache the whole `ConnectIQ` folder**: it also holds the login token, and caches are readable by pull requests from forks.
3. Pull requests from forks have no secrets. Let them restore the cache and build if it hits, and otherwise skip the build with a visible warning so a maintainer builds locally before merging.
4. Generate a throwaway signing key in the job. Set the headless Java flag.
5. Run everything that needs no SDK (manifest checks, README checks, id uniqueness) in a separate job that always runs.

Pin the downloader to a release and verify its checksum rather than piping an install script into a shell. This design was written but not exercised end to end in the work behind this skill, and a CI cache is arguably still "hosting"; say so if you set it up for someone.

## 10. Publishing to the Connect IQ Store

Publishing is done by a person with a Garmin developer account, in the browser; an agent prepares the package.

1. Confirm the manifest lists exactly the supported products. For an update, keep the manifest id unchanged.
2. Build the package: `monkeyc -f monkey.jungle -e -o face.iq -y <publisher's key.der> -r -w`.
3. The publisher uploads the `.iq` on the developer site's "Submit an App" page with a description, screenshots and category.
4. Garmin reviews submissions, normally within 72 hours. Until approved the app is visible only to its owner.

Facts to respect:

- The developer account is personal: one registered account, not shared beyond authorised users, and the publisher must be 18 or over.
- Updates must keep the manifest id and be signed with the same key.
- To test settings and phone integration before release, upload a **beta app**: it needs a different manifest id, is visible only to the owner, and can be updated freely.
- The store listing must be accurate: name the watches supported, any required hardware, and whether anything is paid.
- If the face collects personal data in any way, the publisher is responsible for privacy law compliance (GDPR and similar). A face that only displays on-watch data and sends nothing collects nothing.
- Publishing someone else's open-source face means a new manifest id, your own key, and honouring its licence.

Garmin's review guidelines, in short: nothing unlawful, offensive or unsafe; the app must work, must not drain the battery or harm other features; no misleading descriptions or review manipulation; and no use of intellectual property you do not own or license.

## 11. Licence and policy rules

These constrain what may be committed or published. They are easy to break by accident and awkward to undo once pushed.

**Garmin's files.** The Connect IQ Developer Agreement (section I.b): "You agree not to rent, lease, lend, upload to or host on any website or server, sell, redistribute, or sublicense the Program Materials, in whole or in part." Program Materials include the SDK, tools, sample code and simulators; device files fall under it by inference.

- Do not commit the SDK, device folders, or SDK sample or template files.
- Your own source code is yours to open-source.

**Garmin's name.** The agreement (VIII.a): "You shall not include any marketing of Garmin's name, logo or other trademarks in your Application or in any other materials without Garmin's prior written consent", apart from accurate compatibility statements. The review guidelines add: "Avoid claiming any partnership or affiliation with Garmin."

- Saying a face runs on Garmin watches, and naming the models, is a compatibility statement and fine.
- Avoid Garmin's name in the project or app name and its logo anywhere, including the launcher icon. State that the project is independent.

**Other people's work.** Review guidelines section 3a: "You must own or have a license to use all IP included in or used by your app … Be careful before making any mention of a brand or using any logo or name that is not yours."

- Fonts and images: only with a licence that permits redistribution (see fonts in `resources-and-fonts.md`). Keep the licence file beside the asset and credit it.
- Do not use another company's name or logo, and do not recreate another product's watch face. A similar information layout built from generic elements is ordinary; a copy of a recognisable design, or naming the product it imitates, is the risk. If a user asks for a clone of a branded face, build it with original assets and no branding, tell them plainly that a close copy should not be published, and suggest changing the arrangement before it goes public.

**Keys and build output.** Never commit signing keys, `.prg`, `.iq` or `bin/`.

When a repository has its own contribution rules, they usually encode these points; follow them and mention any conflict rather than deciding silently.

## 12. Versions and releases

A `.prg` loads only on the product it was built for, so a release of one face is a set of files, one per watch. Keep that set coherent:

- **One version per face, not per repository.** An update to one face should never look like an update to another.
- **Keep the version with the face**, in a changelog whose first entry is the current version, so a version cannot change without a note of what changed.
- **Rebuild every watch at every version** and name each file with the face, the version and the product id, for example `horizon-0.2.0-fr965.prg`. The product id in the name is how a user picks the right file.
- **Never edit a published release.** Anything new, including one more supported watch, is a new version. Older versions stay available as history.
- **Numbering:** first number for a redesign or a change that resets users' settings, second for new features or newly supported watches, third for fixes. Stay below 1.0.0 until the face has been confirmed on a real watch.

In the open-watch-faces repository this is implemented as follows (read `CONTRIBUTING.md` there for the current rules):

| Piece | What it does |
|---|---|
| `faces/<name>/CHANGELOG.md` | The first `## x.y.z` heading is the face's current version. `scripts/faces.py version <name>` prints it. |
| `scripts/faces.py sync` | Regenerates the download table in the face's README, the gallery in the root README and `WATCHES.md` (every watch with the faces available for it), all linked to the current version. Never edit those by hand. |
| `scripts/faces.py check` | Fails when a face has no changelog version or when a generated file is stale. |
| `scripts/release.sh <name>` | Maintainer step, run from `main` after a merge: rebuilds every watch in the manifest and publishes release `<name>-v<version>` with the changelog entry as its notes. Versions below 1.0.0 are marked pre-release. `--dry-run` stages the files without publishing. |

So when you change a face there: add a changelog entry at the top with the new version, run `scripts/faces.py sync`, then `scripts/faces.py check`, and leave publishing to the maintainer unless the user asks you to release. The download links point at the new version as soon as the change merges, and go live when the release is published.

