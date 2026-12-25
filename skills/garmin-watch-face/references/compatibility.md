# Making one face work on many watches

Contents:

1. What differs between watches
2. Choosing targets
3. Layout that scales
4. Fonts across screen sizes
5. AMOLED versus MIP
6. API levels: `minApiLevel`, `has` checks and excluded code
7. Memory
8. Non-round screens
9. A worked plan
10. Checklist before claiming support

## 1. What differs between watches

| Axis | Range | Where to find it |
|---|---|---|
| Screen shape | round (most), rectangle, semi-round, semi-octagon | `devices.md` |
| Resolution | 163×156 up to 448×486, in 18 screen families | `devices.md` |
| Display technology | AMOLED (and a few LCD), colour MIP, monochrome MIP | Colour count in `devices.md`; `displayType` from `scripts/devices.py installed` |
| Colours | 65536, 64, 14, 8 or 2 | `devices.md` |
| API level | 1.4 on the oldest to 6.x on current watches | `scripts/devices.py installed` |
| Watch-face memory | 64 KB to 128 KB typically | `devices.md` |
| System font sizes | Different pixel sizes for the same `FONT_*` constant on every device | Per-device pages in the SDK docs |
| Launcher icon size | 30×30 to 70×70 | `devices.md`; the compiler rescales with a warning |
| Touch, buttons | Varies | Irrelevant to a watch face, which takes no input |

The product ids in `devices.md` are what goes in the manifest: `<iq:product id="fenix7"/>`. One id often covers several marketed models (for example `fenix847mm` is the fēnix 8 47mm and 51mm plus tactix 8 and quatix 8).

## 2. Choosing targets

Work in this order, because each step removes watches:

1. **API floor.** The data the face needs sets the lowest API level (see the table in `watch-face-api.md`). `scripts/devices.py installed --min-api 3.2.0` lists what remains.
2. **Screen families.** Decide which shapes and sizes the design can serve. A round digital face written with fractional coordinates serves every round family. Rectangle and semi-octagon screens usually need their own layout.
3. **Display technology.** Supporting any AMOLED watch means writing an always-on view. Supporting monochrome or 8-colour MIP means the design must survive without colour and without anti-aliasing.
4. **What is installed.** You can only build for watches whose device files are on the machine. `scripts/devices.py installed --ids` prints ids ready for the manifest.

Garmin's own advice: "Not all designs can scale to all devices. Before you begin, choose the most important devices to support, and create your design based on their capabilities." It is better to support 30 watches well than 130 badly.

Popular current families, in rough order of how many watches they cover:

- `round-240x240`, `round-260x260`, `round-280x280`: colour MIP (fēnix 5 to 8 Solar, Forerunner 245/255/745/945/955, vívoactive 3/4, Enduro).
- `round-390x390`, `round-416x416`, `round-454x454`: AMOLED (Venu, vívoactive 5/6, Forerunner 165/265/965/970, epix, fēnix 8, Descent Mk3).
- `semioctagon-176x176`: monochrome Instinct 2/3 Solar, with a round sub-window. Treat as a separate design.

## 3. Layout that scales

**Use fractions of the screen size for every position and size.** Take `w = dc.getWidth()` once and write coordinates as integer fractions:

```monkeyc
var w = dc.getWidth();
var cx = w / 2;
var timeY = w * 415 / 1000;      // 41.5% down
var iconR = w * 55 / 1000;       // radius 5.5% of the width
var pen = w / 130 > 2 ? w / 130 : 2;   // scaled stroke with a floor
```

- Multiply before dividing to keep precision (`w * 415 / 1000`, not `w / 1000 * 415`, which is zero).
- Give small things a floor in pixels. A 1.2% stroke is 5 px at 454 but 2 px at 218; below 2 px lines break up, and below about 11 px text is unreadable.
- On round screens, the usable width shrinks away from the centre. At a vertical offset `dy` from the centre of a screen of radius `r`, the half-width is `sqrt(r² - dy²)`. Rows near the top and bottom (beyond about 35% from the centre) hold only short text. Check the widest row at the smallest screen.
- Derive x from the centre and justify text toward it (right-justified on the left side, left-justified on the right), so variable-width values grow outward symmetrically.
- Draw icons from shapes scaled by one size parameter rather than fixed-size bitmaps.

Absolute pixels are acceptable only for a deliberate single-family face. Say so in a comment and in the README, because it is the first thing that breaks when someone adds a watch.

Garmin's alternative mechanisms, useful in some designs:

- **Layouts in XML** with per-family resource folders. Heavier than direct drawing and rarely needed for a face.
- **Monkey Style (`.mss`) personality files**: a CSS-like sheet of named constants (numbers, percentages such as `y: 10%`, colours), read in code as `Rez.Styles.name.prop` and set per product in the jungle with `product.personality = ...`. The compiler inlines them, so they cost no runtime memory. Worth it when the per-device differences are many small numbers.
- **Bitmap scaling**: `scaleX`/`scaleY` on a `<bitmap>` take pixels or a percentage, with `scaleRelativeTo="screen"` (the default) resizing at compile time for each product. One source image then serves every size.

## 4. Fonts across screen sizes

System fonts (`Graphics.FONT_SMALL`, `FONT_NUMBER_HOT` and so on) are the easy path: they exist everywhere and are sized by Garmin for each screen. But the same constant is a different pixel size on each device (on the Forerunner 965, `FONT_NUMBER_HOT` is 152 px and `FONT_XTINY` 37 px), so a layout tuned by eye on one watch will be off on another. Measure with `dc.getFontHeight(font)` and `dc.getTextWidthInPixels(text, font)` instead of assuming.

Custom fonts are bitmaps at a fixed pixel size, so a face with custom fonts needs one set per screen size. The pattern that works:

1. Pick cap heights as fractions of the screen (for example the time at 22% of the width, labels at 5.5% with a floor of 13 px, the always-on time at 17%).
2. Generate each font at each target size with `scripts/gen_font.py`.
3. Put one set in `resources/fonts/` as the default and the others in family-qualified folders, all defining the same font ids:

```
resources/fonts/                    fonts.xml, time.fnt, time.png, ...   (default set)
resources-round-218x218/fonts/      same ids, smaller glyphs
resources-round-454x454/fonts/      same ids, larger glyphs
```

The compiler picks the most specific folder for the product being built, and the code loads `Rez.Fonts.Time` without knowing which it got. A loop like this regenerates everything:

```sh
for size in 218 240 260 280 390 416 454; do
    out="resources-round-${size}x${size}/fonts"; [ "$size" = 260 ] && out="resources/fonts"
    python3 scripts/gen_font.py --ttf Font-Bold.ttf --out "$out/time" \
        --cap-height $((size * 22 / 100)) --chars "0123456789:"
done
```

Every family you list a watch from needs a set, or that watch silently gets the default size.

**Vector fonts** (`Graphics.getVectorFont`, API 4.2.1) scale to any size at run time and support `drawAngledText` and `drawRadialText`, but only on devices that list scalable fonts (the "Vector fonts" column in `devices.md`: roughly the 2022-and-later watches), and only with the faces Garmin ships on that device, not your own font file. Use them as an enhancement behind `if (Graphics has :getVectorFont)`, with a bitmap or system font fallback.

Details on generating and declaring bitmap fonts are in `resources-and-fonts.md`.

## 5. AMOLED versus MIP

| | AMOLED | MIP (memory-in-pixel) |
|---|---|---|
| Watches | Venu, vívoactive 5/6, epix, Forerunner 165/265/965/970, fēnix 8 and E, Approach S70 | fēnix 5 to 7 and Solar models, Forerunner 2xx/7xx/9xx before 265/965, Instinct, Enduro, vívoactive 3/4 |
| Colours | 65536 | 64 (some 14, 8 or 2) |
| Resolution | 360 to 466 px | 163 to 280 px |
| Background | Black. Lit pixels cost battery and burn in | Black or white both fine; always visible in sunlight |
| Asleep | Screen off, or always-on with strict limits | Normal face stays on |
| Seconds while asleep | Not possible | Possible with `onPartialUpdate` |
| Anti-aliasing | Looks smooth | Few grey levels, so thin anti-aliased text looks rough; prefer bold weights and sizes of 13 px or more |

Colour on MIP: a 64-colour screen has four levels per channel: `00`, `55`, `AA`, `FF`. A colour such as `0xFF7A00` is drawn as the nearest palette colour (here `0xFF5500` or `0xFFAA00`). Pick palette values on purpose if exact colour matters, and keep dim greys to `0x555555` and `0xAAAAAA`. On 8- and 14-colour screens, use only the primaries, white and black. On monochrome, everything is black or white: design with shape and weight, not colour.

Detecting the display in code, when one build must behave differently:

```monkeyc
var settings = System.getDeviceSettings();
var amoled = (settings has :requiresBurnInProtection) && settings.requiresBurnInProtection;
```

For larger differences, use per-family resources or the jungle exclusions in the next section rather than run-time branches.

## 6. API levels

`minApiLevel` in the manifest is a promise: the watch must be at least that level to install the face. "Only the major and minor versions are considered when determining device support."

Three tools, from lightest to heaviest:

**`has` checks** for a single newer member, when most of the face works without it:

```monkeyc
if (Weather has :getSunrise) {            // API 3.3.0, face supports 3.2.0
    sunrise = Weather.getSunrise(location, now);
}
if (info has :floorsClimbed) { ... }
if (Toybox has :Complications) { ... }    // whole module
```

The compiler optimises away `has` checks it can resolve at build time for the product, so they are cheap.

**Raise `minApiLevel`** when a feature is central. A weather face without weather is not worth shipping to API 3.1 watches.

**Excluded annotations** when two implementations are both sizeable and you do not want the unused one taking memory. Annotate each version and exclude per product or family in the jungle:

```monkeyc
(:amoled) function drawSleep(dc as Dc) as Void { /* sparse view */ }
(:mip)    function drawSleep(dc as Dc) as Void { /* full view */ }
```
```
base.excludeAnnotations = amoled
round-454x454.excludeAnnotations = mip
round-416x416.excludeAnnotations = mip
round-390x390.excludeAnnotations = mip
```

The jungle can also add source or resource folders per product or family:

```
base.sourcePath = source
round.resourcePath = $(round.resourcePath);resources-round-extra
fenix5plus.sourcePath = $(base.sourcePath);source-legacy
```

Qualifiers available in a jungle: `base`, `round`, `semiround`, `rectangle`, `semioctagon`, a product id, and any shape with a `-<width>x<height>` suffix.

Typical API levels by generation (confirm with `scripts/devices.py installed`): fēnix 3 and vívoactive 1.4; fēnix 5 and vívoactive 3 3.1; fēnix 5 Plus 3.3; fēnix 6 3.4; vívoactive 4 3.3; fēnix 7, epix Pro (Gen 2), Forerunner 965, vívoactive 5 5.2; fēnix 8, vívoactive 6 6.0.

## 7. Memory

The watch-face limit covers code, loaded resources and data together. Exceeding it crashes the face on the watch, and nothing at compile time warns you.

- Limits: 64 KB (fēnix 3, original vívoactive, Instinct Crossover), 96 KB (fēnix 5 and 5 Plus, 6S, vívoactive 3), 112 KB (fēnix 6), 128 KB (most watches since), 512 KB (vívoactive 4). See `devices.md`.
- A debug `.prg` is several times larger than a release one (`-r`): about 110 KB against 25 KB for the same small face. Do not judge memory from the debug file. The release file size is only a rough lower bound on run-time use.
- The simulator's memory viewer is the real measurement. Without it, say that memory on the smallest targets is unconfirmed.
- Font cost grows with glyph count and the square of the size. Subset hard: digits and a colon for the time font. Do not ship a full alphabet at 100 px.
- Load a resource only if this watch needs it (the always-on font only when `requiresBurnInProtection` is true).
- Prefer shapes to bitmaps. Avoid full-screen background images on low-memory targets.
- Keep arrays of constants as `const` at module or class level; avoid building large arrays and strings on every update.
- Since API 5.1.0 the `(:extendedCode)` annotation gives code space beyond the heap at a speed cost; it does not help older watches.

## 8. Non-round screens

- **Rectangle** (Venu Sq family 240×240 and 320×360, Venu X1 448×486, older vívoactive and Forerunner 920XT 205×148): there is no corner clipping, and the aspect ratio is not always 1:1. Use both `dc.getWidth()` and `dc.getHeight()`; do not assume square.
- **Semi-round** (Forerunner 230/235/630/735XT, 215×180): a circle with flat top and bottom.
- **Semi-octagon** (Instinct 2, Instinct 3 Solar, Descent G1; 176×176 and smaller, monochrome): has a separate round sub-window in the top right that the main area must avoid. Garmin's device pages give its geometry. Plan a dedicated layout.

To serve these from one project, branch on `System.getDeviceSettings().screenShape` (compare with `System.SCREEN_SHAPE_ROUND`, `_SEMI_ROUND`, `_RECTANGLE`, `_SEMI_OCTAGON`), or split the drawing code per shape with jungle qualifiers as in section 6.

## 9. A worked plan

Goal: a digital face with weather and a custom font on "as many watches as possible".

1. Weather needs API 3.2.0, so `minApiLevel="3.2.0"`. Sunrise is 3.3.0: guard it with `has`.
2. `scripts/devices.py installed --min-api 3.2.0` gives the buildable candidates. Keep the round ones.
3. Note their families, for example 218, 240, 260, 280, 390, 416, 454. Generate three fonts (time, labels, thin always-on time) at each size into family-qualified resource folders.
4. Write all coordinates as fractions of `w`. Draw icons from shapes.
5. Add the always-on view, used when asleep and `requiresBurnInProtection` is true; the MIP watches keep the full face.
6. Build every product with `-l 3`. Fix what the type checker reports.
7. Render previews, or run the simulator, at 218 and 454 at least: the extremes reveal overflow.
8. In the README, state that support is compile-verified, name the watches actually run, and flag memory on the 96 KB watches as unconfirmed unless measured.

## 10. Checklist before claiming support for a watch

- It builds with `-l 3` for that product id.
- Its screen family has fonts and layout that were looked at, in the simulator or a preview.
- Its API level is at or above `minApiLevel`, and everything newer is behind `has`.
- If AMOLED: the always-on view exists and stays under 10% lit.
- If MIP with few colours: colours and thin text were considered.
- Memory was measured in the simulator, or the README says it was not.
