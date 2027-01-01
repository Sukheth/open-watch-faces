#!/usr/bin/env python3
"""Device facts for Connect IQ watch faces.

    devices.py installed [--min-api X.Y.Z] [--family round-454x454] [--ids]
        Watches whose device files are installed on this machine, with the
        facts only those files carry: display type, API level, watch-face
        memory limit. Only these watches can be built here.
        --ids prints just the product ids (for a manifest or a build loop).

    devices.py reference [--out references/devices.md]
        Rebuild the table of every watch-face-capable device from the HTML
        device reference bundled with the SDK. Run after an SDK update.

    devices.py manifest <manifest.xml>
        Show the products a manifest lists, grouped by screen family, and flag
        any that are not installed (cannot be built) or sit below minApiLevel.

Standard library only. The SDK location comes from CIQ_SDK_HOME or the SDK
Manager's current-sdk.cfg.
"""

import argparse
import json
import os
import re
import sys
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from pathlib import Path

CONFIG_DIRS = [
    Path.home() / "Library/Application Support/Garmin/ConnectIQ",  # macOS
    Path.home() / ".Garmin/ConnectIQ",                             # Linux
    Path(os.environ.get("APPDATA", "")) / "Garmin/ConnectIQ",      # Windows
]
IQ = "{http://www.garmin.com/xml/connectiq}"


def config_dir():
    for path in CONFIG_DIRS:
        if (path / "Devices").is_dir() or (path / "current-sdk.cfg").is_file():
            return path
    return None


def sdk_home():
    if os.environ.get("CIQ_SDK_HOME"):
        return Path(os.environ["CIQ_SDK_HOME"])
    base = config_dir()
    if base and (base / "current-sdk.cfg").is_file():
        return Path((base / "current-sdk.cfg").read_text().strip())
    return None


def version_key(text):
    return [int(part) for part in re.findall(r"\d+", text or "0")]


def installed_devices():
    """Facts from each installed device's compiler.json."""
    base = config_dir()
    devices = []
    if not base:
        return devices
    for path in sorted((base / "Devices").glob("*/compiler.json")):
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        versions = [p.get("connectIQVersion") for p in data.get("partNumbers", []) if p.get("connectIQVersion")]
        memory = [a.get("memoryLimit") for a in data.get("appTypes", []) if a.get("type") == "watchFace"]
        res = data.get("resolution", {})
        devices.append({
            "id": data.get("deviceId", path.parent.name),
            "name": data.get("displayName", ""),
            "family": data.get("deviceFamily", ""),
            "size": f"{res.get('width')}x{res.get('height')}",
            "display": data.get("displayType", "?"),
            "bpp": data.get("bitsPerPixel"),
            # the lowest version across part numbers is the one every unit is guaranteed to have
            "api": min(versions, key=version_key) if versions else "?",
            "watch_face_memory": memory[0] if memory else None,
            "icon": "{width}x{height}".format(**data["launcherIcon"]) if data.get("launcherIcon") else "?",
        })
    return devices


class TableText(HTMLParser):
    """Flattens a device reference page into heading lines and table rows."""

    def __init__(self):
        super().__init__()
        self.rows, self.row, self.cell, self.heading = [], None, None, None
        self.title = None

    def handle_starttag(self, tag, attrs):
        if tag == "tr":
            self.row = []
        elif tag in ("td", "th"):
            self.cell = []
        elif tag == "h1":
            self.heading = []

    def handle_endtag(self, tag):
        if tag == "tr" and self.row is not None:
            self.rows.append(self.row)
            self.row = None
        elif tag in ("td", "th") and self.cell is not None and self.row is not None:
            self.row.append(" ".join("".join(self.cell).split()))
            self.cell = None
        elif tag == "h1" and self.heading is not None:
            if self.title is None:
                self.title = " ".join("".join(self.heading).split())
            self.heading = None

    def handle_data(self, data):
        if self.cell is not None:
            self.cell.append(data)
        if self.heading is not None:
            self.heading.append(data)


def reference_devices(sdk):
    """Every device page in the SDK docs that has a Watch Face app type."""
    folder = sdk / "doc" / "docs" / "Device_Reference"
    devices = []
    for page in sorted(folder.glob("*.html")):
        if page.name == "Overview.html":
            continue
        parser = TableText()
        parser.feed(page.read_text(encoding="utf-8", errors="replace"))
        attrs = {row[0]: row[1] for row in parser.rows if len(row) == 2}
        memory = next((row[1] for row in parser.rows if len(row) >= 2 and row[0] == "Watch Face"), None)
        if not memory or "Id" not in attrs:
            continue
        devices.append({
            "id": attrs["Id"],
            "name": parser.title or attrs["Id"],
            # qualifier spelling: Garmin's build guide writes semiround / semioctagon without the hyphen
            "shape": attrs.get("Screen Shape", "?").replace("semi-", "semi"),
            "size": attrs.get("Screen Size", "?").replace(" ", ""),
            "colors": attrs.get("Display Colors", "?"),
            "touch": "yes" if attrs.get("Touch") == "True" else "no",
            "icon": attrs.get("Launcher Icon Size", "?").replace(" ", ""),
            "watch_face_memory": int(memory) if memory.isdigit() else None,
            "vector_fonts": any(len(row) >= 3 and row[2] == "Scalable" for row in parser.rows),
        })
    return devices


def kb(value):
    return f"{value // 1024} KB" if value else "?"


def cmd_installed(args):
    devices = installed_devices()
    if not devices:
        sys.exit("No installed device files found. Download them with Garmin's SDK Manager.")
    if args.min_api:
        devices = [d for d in devices if version_key(d["api"]) >= version_key(args.min_api)]
    if args.family:
        devices = [d for d in devices if d["family"] == args.family]
    if args.ids:
        print("\n".join(d["id"] for d in devices))
        return
    print(f"{'id':22} {'family':18} {'display':8} {'api':7} {'wf memory':10} {'icon':7} name")
    for d in sorted(devices, key=lambda d: (d["family"], d["id"])):
        print(f"{d['id']:22} {d['family']:18} {d['display']:8} {d['api']:7} {kb(d['watch_face_memory']):10} "
              f"{d['icon']:7} {d['name']}")
    print(f"\n{len(devices)} device(s). Only installed devices can be built on this machine.")


def cmd_reference(args):
    sdk = sdk_home()
    if not sdk or not (sdk / "doc" / "docs" / "Device_Reference").is_dir():
        sys.exit("Connect IQ SDK docs not found. Set CIQ_SDK_HOME.")
    devices = reference_devices(sdk)
    installed = {d["id"]: d for d in installed_devices()}
    version = (sdk / "bin" / "version.txt").read_text().strip() if (sdk / "bin" / "version.txt").is_file() else "?"

    families = {}
    for d in devices:
        families.setdefault((d["shape"], d["size"]), []).append(d)

    def family_sort(key):
        shape, size = key
        width = int(size.split("x")[0]) if size.split("x")[0].isdigit() else 0
        return (shape != "round", shape, -width)

    out = [
        "# Device reference: every watch-face-capable device",
        "",
        f"Generated by `scripts/devices.py reference` from the device pages bundled with Connect IQ SDK {version}. "
        "Do not edit by hand; rerun the script after an SDK update.",
        "",
        "How to read it:",
        "",
        "- **Family** is the resource qualifier (`resources-round-454x454/`) and jungle qualifier for that screen. "
        "`<sdk>/bin/default.jungle` lists the exact qualifiers for the devices installed on a machine; the "
        "`semiround` and `semioctagon` spellings follow Garmin's build guide and were not checked against an "
        "installed device.",
        "- **Colours** tells you the panel: 65536 is a full-colour panel (AMOLED on almost every watch; a few are "
        "LCD), 64, 14 and 8 are memory-in-pixel (MIP) colour panels, 2 is monochrome MIP.",
        "- **WF memory** is the limit for a watch face's code, resources and data together.",
        "- **Vector fonts** means the device lists scalable fonts, usable through `Graphics.getVectorFont` "
        "(API 4.2.1).",
        "- **Display** and **API** are filled only for devices installed on the machine that generated this file, "
        "because Garmin's HTML reference does not state them. For any device, the authoritative values are "
        "`displayType` and `partNumbers[].connectIQVersion` in its `compiler.json`; run "
        "`scripts/devices.py installed`.",
        "",
        "## Families at a glance",
        "",
        "| Family | Devices | Colours | Examples |",
        "|---|---|---|---|",
    ]
    for key in sorted(families, key=family_sort):
        group = families[key]
        colors = "/".join(sorted({d["colors"] for d in group}, key=lambda c: -int(c) if c.isdigit() else 0))
        examples = ", ".join(f"`{d['id']}`" for d in group[:4])
        out.append(f"| `{key[0]}-{key[1]}` | {len(group)} | {colors} | {examples} |")

    for key in sorted(families, key=family_sort):
        out += ["", f"## {key[0]}-{key[1]}", "",
                "| Product id | Name | Colours | Touch | WF memory | Icon | Vector fonts | Display | API |",
                "|---|---|---|---|---|---|---|---|---|"]
        for d in sorted(families[key], key=lambda d: d["id"]):
            local = installed.get(d["id"], {})
            out.append(
                f"| `{d['id']}` | {d['name']} | {d['colors']} | {d['touch']} | {kb(d['watch_face_memory'])} | "
                f"{d['icon']} | {'yes' if d['vector_fonts'] else 'no'} | {local.get('display', '')} | "
                f"{local.get('api', '')} |")
    # Devices newer than the SDK's bundled docs still have installed device files.
    documented = {d["id"] for d in devices}
    extra = [d for d in installed.values() if d["id"] not in documented and d["watch_face_memory"]]
    if extra:
        out += ["", "## Installed devices that this SDK's docs do not cover", "",
                "Newer than the bundled HTML reference; facts are from their `compiler.json`.", "",
                "| Product id | Name | Family | WF memory | Icon | Display | API |",
                "|---|---|---|---|---|---|---|"]
        for d in sorted(extra, key=lambda d: d["id"]):
            out.append(f"| `{d['id']}` | {d['name']} | `{d['family']}` | {kb(d['watch_face_memory'])} | {d['icon']} | "
                       f"{d['display']} | {d['api']} |")

    text = "\n".join(out) + "\n"
    if args.out:
        Path(args.out).write_text(text, encoding="utf-8")
        print(f"{args.out}: {len(devices)} devices in {len(families)} families")
    else:
        print(text)


def cmd_manifest(args):
    root = ET.parse(args.manifest).getroot()
    app = root.find(IQ + "application")
    if app is None:
        sys.exit("No <iq:application> element in that manifest.")
    min_api = app.get("minApiLevel", "0")
    products = [p.get("id") for p in app.iter(IQ + "product")]
    installed = {d["id"]: d for d in installed_devices()}
    groups, problems = {}, []
    for product in products:
        device = installed.get(product)
        if not device:
            problems.append(f"{product}: device files not installed, cannot be built here")
            continue
        groups.setdefault(device["family"], []).append(device)
        if version_key(device["api"]) < version_key(min_api):
            problems.append(f"{product}: API {device['api']} is below minApiLevel {min_api}")
    print(f"{len(products)} product(s), minApiLevel {min_api}")
    for family in sorted(groups):
        displays = sorted({d["display"] for d in groups[family]})
        ids = ", ".join(d["id"] for d in groups[family])
        print(f"  {family:18} {'/'.join(displays):10} {ids}")
    for problem in problems:
        print("  ! " + problem)
    return 1 if problems else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p = sub.add_parser("installed")
    p.add_argument("--min-api")
    p.add_argument("--family")
    p.add_argument("--ids", action="store_true")
    p = sub.add_parser("reference")
    p.add_argument("--out")
    p = sub.add_parser("manifest")
    p.add_argument("manifest")
    args = parser.parse_args()
    return {"installed": cmd_installed, "reference": cmd_reference, "manifest": cmd_manifest}[args.command](args)


if __name__ == "__main__":
    sys.exit(main())
