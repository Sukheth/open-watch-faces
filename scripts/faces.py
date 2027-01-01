#!/usr/bin/env python3
"""Checks and generated pages for the faces in this repository.

    scripts/faces.py check           validate every face against CONTRIBUTING.md (used by CI)
    scripts/faces.py sync            rewrite everything that is generated:
                                       - the download table in each face README
                                       - the gallery in the root README
                                       - WATCHES.md, the per-watch index
    scripts/faces.py version <face>  print a face's current version (top entry of its CHANGELOG.md)
    scripts/faces.py products        print every product id used by any manifest (used by CI)

Standard library only, so it runs anywhere without the Connect IQ SDK.
"""

import json
import os
import re
import sys
import unicodedata
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FACES = ROOT / "faces"
IQ = "{http://www.garmin.com/xml/connectiq}"

# Where releases are published. Change this in a fork that publishes its own.
REPO_URL = "https://github.com/Sukheth/open-watch-faces"

# Permissions Garmin allows for the watchface app type.
ALLOWED_PERMISSIONS = {"Background", "Communications", "ComplicationSubscriber", "Positioning", "UserProfile"}

REQUIRED_SECTIONS = ["Screenshots", "Compatible watches", "What it shows", "Install", "Permissions", "Credits and licences"]
SECTION_ORDER = ["Screenshots", "Compatible watches", "What it shows", "Install", "Settings", "Permissions",
                 "Credits and licences", "Known limitations"]

WATCHES_START, WATCHES_END = "<!-- watches:start -->", "<!-- watches:end -->"
GALLERY_START, GALLERY_END = "<!-- faces:start -->", "<!-- faces:end -->"

NAME_RE = re.compile(r"^[a-z][a-z0-9]*(-[a-z0-9]+)*$")
ID_RE = re.compile(r"^[0-9a-f]{32}$")
VERSION_RE = re.compile(r"^## (\d+\.\d+\.\d+)\b", re.MULTILINE)
IMAGE_RE = re.compile(r'!\[[^\]]*\]\(([^)\s]+)[^)]*\)|<img[^>]*\bsrc="([^"]+)"', re.IGNORECASE)
# A row of the generated download table: | Watch name | [`face-1.2.3-product.prg`](url) |
WATCH_ROW_RE = re.compile(r"^\| (?P<name>.+?) \| \[`[a-z0-9-]+-\d+\.\d+\.\d+-(?P<id>[A-Za-z0-9_]+)\.prg`\]")


# ---------------------------------------------------------------- reading

def face_dirs():
    if not FACES.is_dir():
        return []
    return sorted(p for p in FACES.iterdir() if p.is_dir() and not p.name.startswith("."))


def read_manifest(path):
    """Returns (kind, attributes, product ids, permission ids) for a manifest.xml."""
    root = ET.parse(path).getroot()
    for kind in ("application", "barrel"):
        node = root.find(IQ + kind)
        if node is not None:
            products = [p.get("id") for p in node.iter(IQ + "product")]
            permissions = [p.get("id") for p in node.iter(IQ + "uses-permission")]
            return kind, node.attrib, products, permissions
    raise ValueError("no <iq:application> or <iq:barrel> element")


def face_version(face):
    """The face's current version: the first '## x.y.z' heading in its CHANGELOG.md, or None."""
    changelog = face / "CHANGELOG.md"
    if not changelog.is_file():
        return None
    match = VERSION_RE.search(changelog.read_text(encoding="utf-8"))
    return match.group(1) if match else None


def strip_comments(text):
    """Removes HTML comments, so commented-out examples don't count, but keeps the block markers."""
    markers = (WATCHES_START, WATCHES_END, GALLERY_START, GALLERY_END)
    return re.sub(r"<!--.*?-->", lambda m: m.group(0) if m.group(0) in markers else "", text, flags=re.DOTALL)


def split_sections(text):
    """Returns (title, description, {heading: body}, [headings in order])."""
    title = description = None
    sections, order, current = {}, [], None
    for line in text.splitlines():
        if line.startswith("# ") and title is None:
            title = line[2:].strip()
        elif line.startswith("## "):
            current = line[3:].strip()
            order.append(current)
            sections[current] = []
        elif current is not None:
            sections[current].append(line)
        elif title is not None and description is None and line.strip():
            description = line.strip()
    return title, description, {k: "\n".join(v) for k, v in sections.items()}, order


def images_in(text):
    return [a or b for a, b in IMAGE_RE.findall(text)]


def block(text, start, end):
    """Returns the text between two marker comments, or None if they are missing."""
    if start not in text or end not in text:
        return None
    return text.split(start, 1)[1].split(end, 1)[0]


def replace_block(text, start, end, body):
    before, rest = text.split(start, 1)
    after = rest.split(end, 1)[1]
    return f"{before}{start}\n{body}\n{end}{after}"


def listed_watches(readme_text):
    """Reads the generated download table back as {product id: display name}."""
    names = {}
    for line in (block(readme_text, WATCHES_START, WATCHES_END) or "").splitlines():
        match = WATCH_ROW_RE.match(line.strip())
        if match:
            names[match.group("id")] = match.group("name")
    return names


def sdk_device_name(product):
    """Display name from the locally installed device files, if there are any."""
    for base in ("~/Library/Application Support/Garmin/ConnectIQ/Devices", "~/.Garmin/ConnectIQ/Devices"):
        path = Path(os.path.expanduser(base)) / product / "compiler.json"
        if path.is_file():
            try:
                return json.loads(path.read_text(encoding="utf-8")).get("displayName")
            except (OSError, ValueError):
                return None
    return None


def sort_key(name):
    """Alphabetical order that ignores accents and trademark signs (fēnix sorts as fenix)."""
    plain = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode("ascii")
    return re.sub(r"[^a-z0-9 ]", "", plain.lower())


class Face:
    """Everything the generated pages need to know about one face."""

    def __init__(self, path):
        self.path = path
        self.name = path.name
        self.rel = f"faces/{path.name}"
        self.version = face_version(path)
        self.products = read_manifest(path / "manifest.xml")[2]
        raw = (path / "README.md").read_text(encoding="utf-8")
        self.title, self.description, sections, _ = split_sections(strip_comments(raw))
        self.shots = images_in(sections.get("Screenshots", ""))
        self.watch_names = listed_watches(raw)

    def tag(self):
        return f"{self.name}-v{self.version}"

    def prg(self, product):
        return f"{self.name}-{self.version}-{product}.prg"

    def download_url(self, product):
        return f"{REPO_URL}/releases/download/{self.tag()}/{self.prg(product)}"

    def release_url(self):
        return f"{REPO_URL}/releases/tag/{self.tag()}"


def load_faces():
    faces = []
    for path in face_dirs():
        if (path / "manifest.xml").is_file() and (path / "README.md").is_file() and face_version(path):
            faces.append(Face(path))
    return faces


# ------------------------------------------------------------- generating

def watches_block(face, names):
    """The download table in a face README: one row per watch, linked to the current version's file."""
    rows = sorted(((names.get(p) or p, p) for p in face.products), key=lambda row: sort_key(row[0]))
    lines = [
        f"Version {face.version} · [release notes]({face.release_url()}) · [changelog](CHANGELOG.md)",
        "",
        "| Watch | Download |",
        "|---|---|",
    ]
    lines += [f"| {name} | [`{face.prg(product)}`]({face.download_url(product)}) |" for name, product in rows]
    return "\n".join(lines)


def gallery(faces):
    """The face table in the root README."""
    rows = ["| Preview | Face | Latest version | Watches |", "|---|---|---|---|"]
    for face in faces:
        preview = (f'<a href="{face.rel}"><img src="{face.rel}/{face.shots[0]}" width="160" alt="{face.title}"></a>'
                   if face.shots else "")
        rows.append(f"| {preview} | **[{face.title}]({face.rel})**<br>{face.description or ''} "
                    f"| [{face.version}]({face.release_url()}) "
                    f"| [{len(face.products)}]({face.rel}#compatible-watches) |")
    return "\n".join(rows)


def watch_index(faces):
    """WATCHES.md: every watch, with a thumbnail and download link for each face it can run."""
    watches = {}  # product id -> (display name, [faces])
    for face in faces:
        for product in face.products:
            name = face.watch_names.get(product) or product
            watches.setdefault(product, (name, []))[1].append(face)
    lines = [
        "# Find your watch",
        "",
        "<!-- Generated by scripts/faces.py sync. Do not edit by hand. -->",
        "",
        "Every face available for each watch, at its latest version. Download the file for your watch, "
        "then copy it to the `GARMIN/APPS` folder on the watch over USB "
        "([full steps](README.md#install-a-face)). The face name links to its page, with screenshots "
        "and details.",
        "",
        "Use your browser's find (Ctrl+F or Cmd+F) to jump to your model.",
        "",
        "| Watch | Faces |",
        "|---|---|",
    ]
    for product, (name, on_watch) in sorted(watches.items(), key=lambda item: sort_key(item[1][0])):
        cells = []
        for face in on_watch:
            thumb = (f'<a href="{face.rel}"><img src="{face.rel}/{face.shots[0]}" width="56" align="middle" '
                     f'alt="{face.title}"></a> ' if face.shots else "")
            cells.append(f"{thumb}[{face.title}]({face.rel}) {face.version} · "
                         f"[download]({face.download_url(product)})")
        lines.append(f"| {name} | {'<br>'.join(cells)} |")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------- commands

def check_face(face, seen_ids, errors):
    def err(message):
        errors.append(f"faces/{face.name}: {message}")

    if not NAME_RE.match(face.name):
        err("folder name must be lowercase letters, digits and hyphens")
    for required in ("manifest.xml", "monkey.jungle", "README.md", "CHANGELOG.md"):
        if not (face / required).is_file():
            err(f"missing {required}")
    if not list((face / "source").glob("**/*.mc")):
        err("no Monkey C files in source/")
    if (face / "CHANGELOG.md").is_file() and not face_version(face):
        err("CHANGELOG.md: the first entry must be a version heading such as '## 0.1.0'")

    if not (face / "manifest.xml").is_file():
        return
    try:
        kind, attrs, products, permissions = read_manifest(face / "manifest.xml")
    except (ET.ParseError, ValueError) as exc:
        err(f"manifest.xml: {exc}")
        return
    if kind != "application" or attrs.get("type") != "watchface":
        err('manifest.xml: type must be "watchface"')
    app_id = attrs.get("id", "")
    if not ID_RE.match(app_id):
        err("manifest.xml: id must be 32 lowercase hex characters")
    elif app_id in seen_ids:
        err(f"manifest.xml: id is already used by {seen_ids[app_id]}; generate a new one with uuidgen")
    else:
        seen_ids[app_id] = f"faces/{face.name}"
    if not products:
        err("manifest.xml: list at least one product")
    for permission in permissions:
        if permission not in ALLOWED_PERMISSIONS:
            err(f"manifest.xml: permission {permission} is not available to watch faces")

    readme = face / "README.md"
    if not readme.is_file():
        return
    raw = readme.read_text(encoding="utf-8")
    title, description, sections, order = split_sections(strip_comments(raw))
    if not title:
        err("README.md: start with a '# Name' title")
    if not description or description.startswith(("#", "!", "<")):
        err("README.md: put a one-line description under the title")
    for section in REQUIRED_SECTIONS:
        if section not in sections:
            err(f"README.md: missing section '## {section}'")
    for section in order:
        if section not in SECTION_ORDER:
            err(f"README.md: unexpected section '## {section}' (allowed: {', '.join(SECTION_ORDER)})")
    known = [s for s in order if s in SECTION_ORDER]
    if known != sorted(known, key=SECTION_ORDER.index):
        err("README.md: sections are out of order; expected " + " > ".join(SECTION_ORDER))

    shots = images_in(sections.get("Screenshots", ""))
    if not 1 <= len(shots) <= 3:
        err(f"README.md: Screenshots needs 1 to 3 images, found {len(shots)}")
    for shot in shots:
        if not shot.startswith("screenshots/"):
            err(f"README.md: screenshot {shot} must live in this face's screenshots/ folder")
        elif not (face / shot).is_file():
            err(f"README.md: screenshot {shot} does not exist")

    current = block(raw, WATCHES_START, WATCHES_END)
    if current is None:
        err("README.md: Compatible watches needs the generated block; run scripts/faces.py sync")
    elif face_version(face):
        loaded = Face(face)
        if current.strip() != watches_block(loaded, loaded.watch_names).strip():
            err("README.md: Compatible watches is out of date; run scripts/faces.py sync")


def cmd_check():
    errors = []
    seen_ids = {}
    for extra in (ROOT / "template", ROOT / "barrels" / "common"):
        manifest = extra / "manifest.xml"
        if manifest.is_file():
            try:
                seen_ids[read_manifest(manifest)[1].get("id", "")] = str(extra.relative_to(ROOT))
            except (ET.ParseError, ValueError) as exc:
                errors.append(f"{extra.relative_to(ROOT)}/manifest.xml: {exc}")
    dirs = face_dirs()
    for face in dirs:
        check_face(face, seen_ids, errors)

    if not errors:
        faces = load_faces()
        root_readme = ROOT / "README.md"
        current = block(root_readme.read_text(encoding="utf-8"), GALLERY_START, GALLERY_END) if root_readme.is_file() else None
        if current is None or current.strip() != gallery(faces).strip():
            errors.append("README.md: the face gallery is out of date; run scripts/faces.py sync")
        index = ROOT / "WATCHES.md"
        if not index.is_file() or index.read_text(encoding="utf-8") != watch_index(faces):
            errors.append("WATCHES.md is out of date; run scripts/faces.py sync")

    if errors:
        print("\n".join(errors))
        print(f"\n{len(errors)} problem(s) in {len(dirs)} face(s).")
        return 1
    print(f"{len(dirs)} face(s) OK.")
    return 0


def cmd_sync():
    for path in face_dirs():
        readme = path / "README.md"
        if not ((path / "manifest.xml").is_file() and readme.is_file()):
            continue
        if not face_version(path):
            print(f"faces/{path.name}: no version in CHANGELOG.md, skipped")
            continue
        text = readme.read_text(encoding="utf-8")
        if block(text, WATCHES_START, WATCHES_END) is None:
            print(f"faces/{path.name}: README.md has no {WATCHES_START} block, skipped")
            continue
        face = Face(path)
        # Prefer the SDK's device name, then the name already in the table, then the id
        names = {p: sdk_device_name(p) or face.watch_names.get(p) for p in face.products}
        updated = replace_block(text, WATCHES_START, WATCHES_END, watches_block(face, names))
        if updated != text:
            readme.write_text(updated, encoding="utf-8")
            print(f"faces/{path.name}: updated Compatible watches")

    faces = load_faces()
    root_readme = ROOT / "README.md"
    text = root_readme.read_text(encoding="utf-8")
    if block(text, GALLERY_START, GALLERY_END) is None:
        print(f"README.md has no {GALLERY_START} block, skipped")
    else:
        updated = replace_block(text, GALLERY_START, GALLERY_END, gallery(faces))
        if updated != text:
            root_readme.write_text(updated, encoding="utf-8")
            print("README.md: updated gallery")

    index = ROOT / "WATCHES.md"
    content = watch_index(faces)
    if not index.is_file() or index.read_text(encoding="utf-8") != content:
        index.write_text(content, encoding="utf-8")
        print("WATCHES.md: updated")
    return 0


def cmd_version(name):
    version = face_version(FACES / name)
    if not version:
        print(f"faces/{name}: no version found in CHANGELOG.md", file=sys.stderr)
        return 1
    print(version)
    return 0


def cmd_products():
    products = set()
    for manifest in list(FACES.glob("*/manifest.xml")) + [ROOT / "template" / "manifest.xml"]:
        if manifest.is_file():
            products.update(read_manifest(manifest)[2])
    print("\n".join(sorted(products)))
    return 0


def main():
    args = sys.argv[1:]
    if args == ["check"]:
        return cmd_check()
    if args == ["sync"]:
        return cmd_sync()
    if args == ["products"]:
        return cmd_products()
    if len(args) == 2 and args[0] == "version":
        return cmd_version(args[1])
    print(__doc__.strip())
    return 2


if __name__ == "__main__":
    sys.exit(main())
