# Monkey C for watch faces

Monkey C looks like a mix of Java and Ruby with gradual typing. This page covers what trips people up, not the whole language. The full reference is in the SDK at `<sdk>/doc/docs/Monkey_C/` and the API at `<sdk>/doc/Toybox/`.

Contents:

1. Essentials
2. Types and the strict type checker
3. Type errors you will hit, with fixes
4. Null handling patterns
5. Numbers
6. Symbols, `has`, and `instanceof`
7. Annotations
8. Naming and layout conventions
9. Things that do not exist

## 1. Essentials

```monkeyc
import Toybox.Graphics;       // makes Graphics.* and its types available
import Toybox.Lang;           // Number, String, Array, ... type names
import Toybox.WatchUi;

class MyView extends WatchUi.WatchFace {

    private const ORANGE = 0xFF7A00;                 // class constant
    private var _sleeping as Boolean = false;        // typed member

    function initialize() {
        WatchFace.initialize();                      // always call the superclass first
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();                       // local, type inferred
        var text = w.format("%d") + " px";
        dc.drawText(w / 2, 10, Graphics.FONT_SMALL, text, Graphics.TEXT_JUSTIFY_CENTER);
    }
}

module MyHelpers {                                   // a namespace of functions and constants
    const NO_VALUE = "--";

    function clamp(value as Number, low as Number, high as Number) as Number {
        return value < low ? low : (value > high ? high : value);
    }
}
```

- `import` brings in a module and its type names. (`using X as Y;` is the older form that only aliases.)
- No semicolon-free style, no `let`: locals are `var`, constants `const`.
- Strings concatenate with `+`. Format numbers with `number.format("%02d")`, `"%.1f"`, `"%d"`. `Lang.format("$1$ of $2$", [a, b])` substitutes positionally.
- Arrays `[1, 2, 3]`, dictionaries `{:key => value, "k" => v}`. `array.size()`.
- `for (var i = 0; i < n; i++)`, `while`, `if / else if / else`, `switch`, the ternary `a ? b : c`, `try / catch (e) / finally`.
- Comparison of strings uses `.equals()`, not `==`.
- Method references for callbacks: `method(:onTimer)`.
- Comments `//` and `/* */`; `//!` is a doc comment.

## 2. Types and the strict type checker

Compile with `-l 3` (strict). Levels: 0 off, 1 gradual, 2 informative, 3 strict. The checker is the only static safety net, and its errors correspond to real crashes on the watch.

Type syntax:

```monkeyc
var count as Number = 0;
var name as String? = null;                    // nullable: same as "String or Null"
var font as FontType = Graphics.FONT_SMALL;
var pair as [Number, Number] = [1, 2];         // tuple
var list as Array<Number> = [] as Array<Number>;
var map as Dictionary<String, Number> = {};

function f(a as Number, b as Float or Null) as String { ... }
function getInitialView() as [Views] or [Views, InputDelegates] { ... }
```

- `Numeric` means Number, Long, Float or Double.
- `as` in an expression is an unchecked cast: `WatchUi.loadResource(Rez.Fonts.Time) as FontType`. Use it where the API returns a broad type and you know the real one.
- Members need a declared type and an initial value (or assignment in `initialize`).
- A system font constant makes a good typed placeholder for a font loaded later in `onLayout`.

## 3. Type errors you will hit, with fixes

**"Cannot find symbol ':toString' on type 'Null'"**

The checker does not narrow a member access. Testing `info.steps != null` and then using `info.steps` re-reads the member, which could be null again.

```monkeyc
// fails
dc.drawText(x, y, font, info.steps != null ? info.steps.toString() : "--", justify);

// works: copy to a local, test and use the local
var steps = info.steps;
var text = steps != null ? steps.toString() : "--";
```

**"Passing 'PolyType<Double or Float>' as parameter N of non-poly type 'Float'"**

`Math.cos`, `Math.sin`, `Math.sqrt` and friends return Float or Double.

```monkeyc
var offset = Math.cos(angle).toFloat();
```

**A value from `Properties.getValue` or `Storage.getValue` used as a number**

They return a union of every storable type. Narrow with `instanceof`:

```monkeyc
var value = Application.Properties.getValue("Accent");
if (value instanceof Number) { color = COLORS[value]; }
```

**Array or dictionary element type errors**

Give literals a type when the checker cannot infer one: `[] as Array<String>`, `{} as Dictionary<String, Number>`.

**Symbol not found on a newer API member**

The member exists only above your `minApiLevel`. Guard with `has` (section 6) or raise the level.

**Gregorian fields**

`Gregorian.info(moment, Time.FORMAT_MEDIUM)` gives `day_of_week` and `month` as strings; `FORMAT_SHORT` gives them as numbers. The declared type is a union, so cast: `(info.day_of_week as String).toUpper()`.

**App accessor**

`Application.getApp()` returns `AppBase`; cast to call your own methods: `(Application.getApp() as MyFaceApp).onSettingsChanged()`.

When an error message is unclear, the pattern is nearly always "this expression could be a type you did not handle". Assign it to a local, check what it can be in the API docs, and narrow or cast.

## 4. Null handling patterns

Treat every sensor-like reading as optional.

```monkeyc
// chain with locals
var info = Activity.getActivityInfo();
var hr = info != null ? info.currentHeartRate : null;
if (hr == null) {
    var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
    if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
        hr = sample.heartRate;
    }
}
var text = hr != null ? hr.toString() : "--";
```

- Put each reading behind a small function that returns a display string and never null. The drawing code then stays simple and cannot crash on missing data.
- Wrap calls that throw for a missing item (complications, property keys) in `try / catch`.
- An uncaught exception in `onUpdate` crashes the face: it quits or shows an 'IQ!' icon, and the watch logs it to `GARMIN/APPS/LOGS/CIQ_LOG.YAML`.

## 5. Numbers

- `Number` is a 32-bit integer; `/` between two Numbers truncates. `w * 415 / 1000` is fine; `w / 1000 * 415` is zero.
- Write a float literal to force float division: `value / 100000.0`.
- `Float` is 32-bit; `Double` and `Long` literals take `d` and `l` suffixes.
- Convert with `.toNumber()`, `.toFloat()`, `.toString()`. `Math.round(x)` rounds; add `.toNumber()` for an integer.
- `%` works on integers. Hex literals: `0xFF7A00`. Colours are 24-bit RGB Numbers; `Graphics.COLOR_*` constants cover the basics, plus `COLOR_TRANSPARENT`.
- Drawing calls accept floats for coordinates, but integer maths is cheaper and exact.

## 6. Symbols, `has`, and `instanceof`

Symbols (`:heart`, `:onTimer`) are lightweight constants, good for selecting an icon or naming a method.

`has` tests whether an object or module provides a member at run time. It is how one build spans API levels:

```monkeyc
if (Weather has :getSunrise) { ... }                 // function added in 3.3.0
if (settings has :requiresBurnInProtection) { ... }  // field added in 3.0.12
if (Toybox has :Complications) { ... }               // whole module, 4.2.0
if (dc has :setAntiAlias) { dc.setAntiAlias(true); } // 3.2.0
```

`instanceof` tests a value's class: `value instanceof Number`, `instanceof String`, `instanceof Lang.Boolean`.

For values stored in settings, plain integer constants are easier under the type checker than `enum` types:

```monkeyc
const FIELD_NONE = 0;
const FIELD_STEPS = 1;
const FIELD_COUNT = 2;
```

## 7. Annotations

Written in parentheses before a declaration.

| Annotation | Effect |
|---|---|
| `(:test)` | A unit test for the Run No Evil framework; excluded from normal builds. |
| `(:debug)` | Excluded from release builds. |
| `(:release)` | Excluded from debug builds. |
| `(:background)` | Code available to the background process. |
| `(:glance)` | Code available in glance mode (widgets). |
| `(:typecheck(false))` | Turn the type checker off for one declaration. Last resort. |
| `(:extendedCode)` | API 5.1.0. Places code outside the heap, paged in on demand. |
| any name of your own | A label for `excludeAnnotations` in the jungle, or a barrel section. |

A unit test:

```monkeyc
import Toybox.Test;

(:test)
function shiftStaysInRange(logger as Logger) as Boolean {
    var shift = FaceKit.AlwaysOn.shift(7);
    logger.debug("shift = " + shift);
    return shift[0].abs() <= 4 && shift[1].abs() <= 4;   // true passes
}
```

Tests run only in the simulator: build with `-t`, then `monkeydo app.prg <device> -t`.

## 8. Naming and layout conventions

From Garmin's coding conventions:

- Classes and modules `UpperCamel`; functions and variables `lowerCamel`; private members `_lowerCamel`; constants `UPPER_SNAKE`.
- Enum members share a prefix (`COLOR_RED`).
- One class per file, named after the class. Four-space indents. Opening brace on the same line.
- Call the superclass `initialize` first in every `initialize`.
- Avoid globals and public static members; use a module or pass values.

## 9. Things that do not exist

Saves time looking for them:

- No string interpolation, no regular expressions, no generics you can define, no lambdas (use `method(:name)`).
- No threads. A watch face has timers only while awake.
- No file system or network from the face itself (network only from a background service with `Background` and `Communications`).
- No floating layout engine worth using for a face; you compute positions.
- `System.println` output appears only in the simulator console, not on the watch.
- No reflection beyond `has`, `instanceof` and `method()`.
