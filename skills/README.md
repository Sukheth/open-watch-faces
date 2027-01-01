# Agent skills

Skills in this folder teach AI coding agents how to work on Garmin watch faces. Each is a folder with a `SKILL.md` and supporting references and scripts.

| Skill | What it covers |
|---|---|
| [`garmin-watch-face`](garmin-watch-face/SKILL.md) | Building, porting, debugging and publishing Connect IQ watch faces in Monkey C: the workflow, every watch-face-capable device by screen family, multi-watch compatibility, always-on rules, data sources and permissions, fonts and resources, builds without a display, CI, and the licence rules. |

## Using a skill

Copy the skill folder to where your agent loads skills from. For Claude Code:

```sh
cp -R skills/garmin-watch-face ~/.claude/skills/            # for every project
cp -R skills/garmin-watch-face <project>/.claude/skills/    # for one project
```

The skill is self-contained and works outside this repository. Its scripts need Python 3; `gen_font.py` and `bmfont_preview.py` also need Pillow.

## Keeping it current

- The facts come from the documentation bundled with Connect IQ SDK 9.2.0 and from building the faces in this repository; the device table was generated with SDK 9.3.1. Each reference says where something was not verified.
- `garmin-watch-face/references/devices.md` is generated from the SDK's device pages. After an SDK update run:

  ```sh
  skills/garmin-watch-face/scripts/devices.py reference --out skills/garmin-watch-face/references/devices.md
  ```
- `garmin-watch-face/scripts/gen_font.py` is a copy of the repository's `scripts/gen_font.py`; change both together.
