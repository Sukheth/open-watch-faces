# Project files, resources and fonts

Contents:

1. Project layout
2. `manifest.xml`
3. `monkey.jungle`
4. Resource folders and qualifiers
5. Strings and languages
6. Custom bitmap fonts
7. Bitmaps and the launcher icon
8. Shared libraries (Monkey Barrels)

## 1. Project layout

```
my-face/
  manifest.xml        identity, type, supported products, permissions
  monkey.jungle       build configuration; names the manifest
  source/             Monkey C (.mc), one class per file
  resources/
    strings/strings.xml
    drawables/drawables.xml + launcher_icon.png
    fonts/fonts.xml + .fnt/.png pairs        (optional)
    settings/properties.xml + settings.xml   (optional)
  resources-<qualifier>/   overrides for a device, family or language
  bin/                build output; never committed
```

Resource XML files can sit anywhere under a resources folder; the subfolder names are convention. The compiler generates a `Rez` module from them: `Rez.Strings.AppName`, `Rez.Fonts.Time`, `Rez.Drawables.LauncherIcon`.

A build takes exactly one manifest ("There can be only one manifest file defined within the set of jungle files provided"). A repository holding several faces keeps each as its own project folder and builds them separately.

## 2. `manifest.xml`

```xml
<?xml version="1.0"?>
<iq:manifest version="3" xmlns:iq="http://www.garmin.com/xml/connectiq">
    <iq:application id="6ce3232befe24253a62663c89581ed6d" type="watchface"
                    name="@Strings.AppName" entry="MyFaceApp"
                    launcherIcon="@Drawables.LauncherIcon" minApiLevel="3.2.0">
        <iq:products>
            <iq:product id="fenix7"/>
            <iq:product id="fr965"/>
        </iq:products>
        <iq:permissions>
            <iq:uses-permission id="UserProfile"/>
        </iq:permissions>
        <iq:languages>
            <iq:language>eng</iq:language>
        </iq:languages>
        <iq:barrels/>
    </iq:application>
</iq:manifest>
```

| Field | Rule |
|---|---|
| `id` | A 128-bit UUID written as 32 hex characters. Generate a new one per face. It identifies the app on the watch and in the store; an update must keep it, and a copy must not. |
| `type` | `watchface`. (Others: `datafield`, `widget`, `watch-app`, `audio-content-provider-app`.) |
| `name` | Must reference a string resource. |
| `entry` | The class extending `Application.AppBase`. |
| `launcherIcon` | Must reference a bitmap. Garmin: "the icon resource should not be re-used within your application." |
| `minApiLevel` | Lowest Connect IQ version that may install the face. Only major and minor are compared. |
| `<iq:products>` | Every watch the face supports, by product id. The store export builds one binary per product. List only watches you have verified. |
| `<iq:permissions>` | Only those a watch face may use (see `watch-face-api.md`). |
| `<iq:languages>` | Languages you provide strings for. |
| `<iq:barrels>` | `<iq:depends name="FaceKit" version="0.1.0"/>` per library used. Version may be exact, `>=`, or `~>`. |

## 3. `monkey.jungle`

The jungle is the build configuration. The minimum:

```
project.manifest = manifest.xml
base.sourcePath = source
```

Without `base.sourcePath`, the default takes every `.mc` file under the project folder, including any stray copies.

Syntax: `qualifier.property = value`, one per line, `#` for comments, values separated by `;`, `$(qualifier.property)` to reference another value. Paths are relative to the jungle file. Paths with spaces need quotes.

| Property | Meaning |
|---|---|
| `project.manifest` | Path to the manifest. Exactly one across all jungle files. |
| `project.typecheck` | 0 to 3, same as `-l`. |
| `project.optimization` | Same as `-O`. |
| `<q>.sourcePath` | Source folders for that qualifier. |
| `<q>.resourcePath` | Resource folders. Later entries override earlier ones by resource id. |
| `<q>.excludeAnnotations` | Annotations whose code is left out for that qualifier. |
| `<q>.barrelPath` | `.barrel` files, folders of them, or a barrel project's `.jungle`. |
| `<q>.<Barrel>.annotations` | Which annotated parts of a barrel to import. |
| `<q>.lang.<code>` | Extra string folders for a language. |
| `<q>.personality` | Monkey Style (`.mss`) files. |

Qualifiers: `base` (all products), `round`, `semiround`, `rectangle`, `semioctagon`, any of those with `-<width>x<height>`, or a product id.

When extending a path, include the existing value, or you replace the defaults:

```
fenix7.resourcePath = $(fenix7.resourcePath);resources-fenix-extra
```

The SDK applies its own default jungle first (`<sdk>/bin/default.jungle`, for reference), which is what makes the `resources-<qualifier>` folder names below work without any configuration.

## 4. Resource folders and qualifiers

A folder named `resources-<qualifier>` overrides resources **with the same id** from `resources/` when building a matching product. Everything else still comes from the base folder.

| Folder | Applies to |
|---|---|
| `resources-fenix7/` | That product only. Highest precedence. |
| `resources-round-454x454/` | Round screens of exactly that size. |
| `resources-round/` | All round screens. |
| `resources-fre/` | French strings on all devices. |
| `resources-round-fre/` | French strings on round devices. |

Rules, from Garmin's build guide:

- The shape must come first and is required: `resources-218x218` and `resources-218x218-round` are ignored.
- A device qualifier cannot be combined with a family qualifier in one folder name (`resources-round-fenix3` is skipped).
- More specific beats less specific: device, then shape with size, then shape, then base.
- A language code, if present, goes last.

Family names for every device are the section headings in `devices.md`, for example `round-260x260`, `rectangle-320x360`, `semioctagon-176x176`. For the devices installed on a machine, `<sdk>/bin/default.jungle` lists every valid qualifier and its folder name.

Resources can also carry a `scope` attribute (API 3.1.0): `foreground` (default), `background` or `glance`. Only relevant if the face has a background service.

## 5. Strings and languages

```xml
<strings>
    <string id="AppName">My Face</string>
    <string id="TopFieldTitle">Top field</string>
</strings>
```

- Translations go in `resources-<lang>/strings/strings.xml` with the same ids. Codes are ISO 639-2 (`eng`, `fre`, `deu`, `spa`, `ita`, `jpn`, `zhs`, …). A missing translation falls back to the base string.
- List each language in the manifest, or its overrides are ignored.
- `translatable="false"` marks a string that should not be localised. `scope="settings"` keeps a string that only the phone settings use out of the watch binary.
- Day and month names from `Gregorian.info(..., Time.FORMAT_MEDIUM)` follow the watch language. If a custom font has only A to Z, a watch set to another language will show gaps: either use a system font for those strings, format the date from numbers, or include the extra glyphs.

## 6. Custom bitmap fonts

Connect IQ custom fonts are bitmap fonts in the BMFont text format: a `.fnt` descriptor plus a PNG atlas. Facts that shape how you use them:

- **Fixed size.** Each font is one pixel size. Different screen sizes need separate fonts (see `compatibility.md`).
- **Only the glyphs you include.** A character missing from the font draws nothing. Subsetting is how you keep memory down, so decide the character set deliberately: for a time font, `0123456789:`; for labels, digits, `A-Z`, space and the punctuation you actually draw. If there is no lowercase, `.toUpper()` every string.
- **One colour.** The atlas is a one-channel mask; `dc.setColor` chooses the colour at draw time. Multi-colour text means drawing two fonts or two strings.
- **Anti-aliasing is off by default.** "The font converter defaults to non-anti-aliased 1-bit fonts to save memory." Set `antialias="true"` for smooth edges, at a memory cost.

Declaring:

```xml
<fonts>
    <font id="Time" filename="time.fnt" antialias="true"/>
    <font id="Small" filename="small.fnt" antialias="true" filter="0123456789:"/>
</fonts>
```

`filter` keeps only the listed characters from a larger font file. Load with `WatchUi.loadResource(Rez.Fonts.Time) as FontType` in `onLayout`, and keep the result in a member variable.

### Generating them

`scripts/gen_font.py` renders a subset straight from a TTF or OTF (needs Pillow):

```sh
python3 scripts/gen_font.py --ttf fonts-src/Rajdhani-Bold.ttf \
    --out resources/fonts/time --cap-height 100 --chars "0123456789:"
python3 scripts/gen_font.py --ttf fonts-src/Rajdhani-SemiBold.ttf \
    --out resources/fonts/small --cap-height 20 \
    --chars "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ:/-%.° "
```

- `--cap-height` is the pixel height of the reference glyph (the first visible character, or `--reference`). Sizing by cap height rather than point size makes fonts from different families match.
- It fits the line height to the glyphs you chose. This matters: `TEXT_JUSTIFY_VCENTER` centres the font's line box, so a font exported with its full ascent and descent sits visibly low or high. Note that a tall glyph in the set (such as `/`, `%` or `Q`) enlarges the box for all.
- Keep the source font, its licence file and the exact commands in the face folder (a `fonts-src/` folder with a `build-fonts.sh`), so the atlases can be regenerated and audited.

Garmin's documented route is the BMFont desktop tool, exporting text `.fnt` with the Unicode charset; that works too but is manual and Windows-only.

Tricks from Garmin's custom-font guide, for effects: draw the same text with two differently masked fonts to get an outline and fill in different colours; draw a filled rectangle, then the text with a transparent foreground and black background, to use the glyphs as a cut-out mask; draw characters one at a time with your own coordinates for diagonal or curved text. Monospaced fonts make all of these easier.

### Font licences

Shipping a font, or bitmaps rendered from it, in a repository or an app is redistribution. Use fonts whose licence allows it:

- **SIL Open Font License 1.1**: allowed. Fonts "may be bundled, redistributed and/or sold with any software, provided that each copy contains the above copyright notice and this license." Keep the `OFL.txt` with the font. A rendered bitmap subset is a modified version, so if the licence names a Reserved Font Name, do not use that name for your derived files (call them `time.fnt`, not `SquadaOne.fnt`).
- **Subscription or marketplace fonts** (Envato Elements, most foundry desktop licences): not allowed. Envato's terms say you can't "redistribute the Font" or "incorporate or distribute the Font … within an End Product", even for free.
- **"Free for personal use"** fonts: not allowed in a published face.

Google Fonts' `ofl/` directory is a convenient source of OFL fonts with their licence files. Read the first lines of the `OFL.txt` for reserved names.

## 7. Bitmaps and the launcher icon

```xml
<drawables>
    <bitmap id="LauncherIcon" filename="launcher_icon.png"/>
    <bitmap id="Background" filename="bg.png" scaleX="100%" scaleRelativeTo="screen"/>
</drawables>
```

- Accepted: PNG, JPG, BMP, GIF, SVG. The compiler converts each bitmap for each product.
- `scaleX` / `scaleY`: pixels or a percentage; with `scaleRelativeTo="screen"` (default) the image is resized for each product at compile time. One source then serves every screen.
- `packingFormat` (API 4.0.0): `png` (lossless, slowest to load), `jpg` (no alpha), `yuv` (lossy with alpha), or `default`.
- `dithering`: `floyd_steinberg` or `none`. `automaticPalette` and an optional `<palette>` control colour mapping on limited-colour screens.
- Load in `onLayout`: `WatchUi.loadResource(Rez.Drawables.Background) as BitmapResource`.

Bitmaps are the main memory risk in a watch face. A full-screen image on a 96 KB watch can exhaust the budget alone. Prefer drawing with shapes.

**Launcher icon.** Each device wants its own size, from 30×30 to 70×70 (see `devices.md`). A single icon is rescaled automatically, with a compiler warning per product that is safe to ignore; supply per-device icons through qualified folders only if the scaled result looks poor. Make your own icon. Garmin's brand rules say "You cannot use any elements of Garmin branding in your icon without express permission from Garmin."

## 8. Shared libraries (Monkey Barrels)

A barrel is a library project: its own `manifest.xml` with `<iq:barrel>` instead of `<iq:application>`, a jungle, and source wrapped in one module.

```xml
<iq:manifest version="3" xmlns:iq="http://www.garmin.com/xml/connectiq">
    <iq:barrel id="851cec552b2f41deb139640d55d87728" module="FaceKit" version="0.1.0" minApiLevel="3.1.0">
        <iq:products/>
        <iq:permissions/>
        <iq:languages/>
        <iq:barrels/>
        <iq:annotations>
            <iq:annotation>Data</iq:annotation>
            <iq:annotation>AlwaysOn</iq:annotation>
        </iq:annotations>
    </iq:barrel>
</iq:manifest>
```

```monkeyc
module FaceKit {
    (:Data)
    module Data {
        function steps() as String { ... }
    }

    (:AlwaysOn)
    module AlwaysOn {
        function shift(minute as Number) as [Number, Number] { ... }
    }
}
```

Using it from a face, linked by source so changes need no export step:

```
# face's monkey.jungle
base.barrelPath = ../../barrels/common/monkey.jungle
base.FaceKit.annotations = Data;AlwaysOn
```
```xml
<!-- face's manifest.xml -->
<iq:barrels>
    <iq:depends name="FaceKit" version="0.1.0"/>
</iq:barrels>
```

Then call `FaceKit.Data.steps()` directly; no import is needed.

Notes:

- Sub-modules directly under the barrel module should each carry an annotation, and each annotation must be declared in the barrel's manifest. Faces import only the annotations they list.
- A barrel with an empty `<iq:products/>` builds fine with faces for any watch (verified with SDK 9.2.0).
- Code that needs a permission makes every face using it need that permission. Keep permission-dependent code in the face.
- A barrel cannot be named `Toybox`, and all its files must live under its own folder.
- `barrelbuild -o out.barrel -f barrel.jungle` packages one for distribution; `barreltest` runs its unit tests.
- Barrel resources are referenced as `@BarrelName.Drawables.id` in XML and `BarrelName.Rez.Drawables.id` in code.
