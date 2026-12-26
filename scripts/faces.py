#!/usr/bin/env python3
"""Checks and generated README sections for the faces in this repository.

    scripts/faces.py check     validate every face against CONTRIBUTING.md (used by CI)
    scripts/faces.py sync      rewrite the generated README blocks:
                                 - "Compatible watches" in each face README, from its manifest
                                 - the gallery in the root README
    scripts/faces.py products  print every product id used by any manifest (used by CI)

Standard library only, so it runs anywhere without the Connect IQ SDK.
"""

import json
import os
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FACES = ROOT / "faces"
IQ = "{http://www.garmin.com/xml/connectiq}"

# Permissions Garmin allows for the watchface app type.
ALLOWED_PERMISSIONS = {"Background", "Communications", "ComplicationSubscriber", "Positioning", "UserProfile"}

REQUIRED_SECTIONS = ["Screenshots", "Compatible watches", "What it shows", "Install", "Permissions", "Credits and licences"]
OPTIONAL_SECTIONS = ["Settings", "Known limitations"]
SECTION_ORDER = ["Screenshots", "Compatible watches", "What it shows", "Install", "Settings", "Permissions",
                 "Credits and licences", "Known limitations"]

WATCHES_START, WATCHES_END = "<!-- watches:start -->", "<!-- watches:end -->"
GALLERY_START, GALLERY_END = "<!-- faces:start -->", "<!-- faces:end -->"

NAME_RE = re.compile(r"^[a-z][a-z0-9]*(-[a-z0-9]+)*$")
ID_RE = re.compile(r"^[0-9a-f]{32}$")
IMAGE_RE = re.compile(r'!\[[^\]]*\]\(([^)\s]+)[^)]*\)|<img[^>]*\bsrc="([^"]+)"', re.IGNORECASE)
WATCH_LINE_RE = re.compile(r"^- (?:(?P<name>.+?) \()?`(?P<id>[A-Za-z0-9_]+)`\)?\s*$")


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


def watch_entries(readme_text):
    """Parses the generated watch list into [(product id, display name or None)]."""
    body = block(readme_text, WATCHES_START, WATCHES_END)
    entries = []
    if body is not None:
        for line in body.strip().splitlines():
            match = WATCH_LINE_RE.match(line.strip())
            if match:
                entries.append((match.group("id"), match.group("name")))
    return entries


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


def gallery():
    rows = ["| Preview | Face | Works on |", "|---|---|---|"]
    for face in face_dirs():
        readme = face / "README.md"
        if not readme.is_file():
            continue
        text = strip_comments(readme.read_text(encoding="utf-8"))
        title, description, sections, _ = split_sections(text)
        shots = images_in(sections.get("Screenshots", ""))
        rel = f"faces/{face.name}"
        preview = f'<a href="{rel}"><img src="{rel}/{shots[0]}" width="160" alt="{title}"></a>' if shots else ""
        entries = watch_entries(text)
        if len(entries) > 5:
            # too many to list in a table cell: link to the face's own list
            watches = f"{len(entries)} watches ([list]({rel}#compatible-watches))"
        else:
            watches = ", ".join(name or f"`{pid}`" for pid, name in entries)
        rows.append(f"| {preview} | **[{title}]({rel})**<br>{description or ''} | {watches} |")
    return "\n".join(rows)


def check_face(face, seen_ids, errors):
    def err(message):
        errors.append(f"faces/{face.name}: {message}")

    if not NAME_RE.match(face.name):
        err("folder name must be lowercase letters, digits and hyphens")

    for required in ("manifest.xml", "monkey.jungle", "README.md"):
        if not (face / required).is_file():
            err(f"missing {required}")
    if not list((face / "source").glob("**/*.mc")):
        err("no Monkey C files in source/")
    if (face / "manifest.xml").is_file():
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
    else:
        return

    readme = face / "README.md"
    if not readme.is_file():
        return
    text = strip_comments(readme.read_text(encoding="utf-8"))
    title, description, sections, order = split_sections(text)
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

    listed = [pid for pid, _ in watch_entries(text)]
    if block(text, WATCHES_START, WATCHES_END) is None:
        err("README.md: Compatible watches needs the generated block; run scripts/faces.py sync")
    elif sorted(listed) != sorted(products):
        err("README.md: Compatible watches does not match manifest.xml; run scripts/faces.py sync")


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
    faces = face_dirs()
    for face in faces:
        check_face(face, seen_ids, errors)

    root_readme = ROOT / "README.md"
    if root_readme.is_file():
        current = block(root_readme.read_text(encoding="utf-8"), GALLERY_START, GALLERY_END)
        if current is None or current.strip() != gallery().strip():
            errors.append("README.md: the face gallery is out of date; run scripts/faces.py sync")

    if errors:
        print("\n".join(errors))
        print(f"\n{len(errors)} problem(s) in {len(faces)} face(s).")
        return 1
    print(f"{len(faces)} face(s) OK.")
    return 0


def cmd_sync():
    for face in face_dirs():
        readme, manifest = face / "README.md", face / "manifest.xml"
        if not (readme.is_file() and manifest.is_file()):
            continue
        text = readme.read_text(encoding="utf-8")
        if block(text, WATCHES_START, WATCHES_END) is None:
            print(f"faces/{face.name}: README.md has no {WATCHES_START} block, skipped")
            continue
        known = dict(watch_entries(text))
        lines = []
        for product in read_manifest(manifest)[2]:
            name = sdk_device_name(product) or known.get(product)
            lines.append(f"- {name} (`{product}`)" if name else f"- `{product}`")
        updated = replace_block(text, WATCHES_START, WATCHES_END, "\n".join(lines))
        if updated != text:
            readme.write_text(updated, encoding="utf-8")
            print(f"faces/{face.name}: updated Compatible watches")

    root_readme = ROOT / "README.md"
    text = root_readme.read_text(encoding="utf-8")
    if block(text, GALLERY_START, GALLERY_END) is None:
        print(f"README.md has no {GALLERY_START} block, skipped")
        return 0
    updated = replace_block(text, GALLERY_START, GALLERY_END, gallery())
    if updated != text:
        root_readme.write_text(updated, encoding="utf-8")
        print("README.md: updated gallery")
    return 0


def cmd_products():
    products = set()
    for manifest in list(FACES.glob("*/manifest.xml")) + [ROOT / "template" / "manifest.xml"]:
        if manifest.is_file():
            products.update(read_manifest(manifest)[2])
    print("\n".join(sorted(products)))
    return 0


def main():
    commands = {"check": cmd_check, "sync": cmd_sync, "products": cmd_products}
    if len(sys.argv) != 2 or sys.argv[1] not in commands:
        print(__doc__.strip())
        return 2
    return commands[sys.argv[1]]()


if __name__ == "__main__":
    sys.exit(main())
