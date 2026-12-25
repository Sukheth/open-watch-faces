#!/usr/bin/env bash
# Creates a new watch face from template/.
#
#   scripts/new-face.sh <folder-name> ["Display Name"]
#   scripts/new-face.sh night-owl "Night Owl"
#
# The folder name is lowercase letters, digits and hyphens. The display name
# defaults to the folder name in title case. The new face gets its own app ID.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
    sed -n '2,8p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 2
fi

name="$1"
if ! printf '%s' "$name" | grep -Eq '^[a-z][a-z0-9]*(-[a-z0-9]+)*$'; then
    echo "error: folder name must be lowercase letters, digits and hyphens, e.g. night-owl" >&2
    exit 2
fi

dest="$root/faces/$name"
if [ -e "$dest" ]; then
    echo "error: faces/$name already exists" >&2
    exit 2
fi

# night-owl -> "Night Owl" (display) and "NightOwl" (class prefix)
title_case="$(printf '%s' "$name" | awk -F- '{ for (i = 1; i <= NF; i++) $i = toupper(substr($i, 1, 1)) substr($i, 2); print }' OFS=' ')"
display="${2:-$title_case}"
class="$(printf '%s' "$title_case" | tr -d ' ')"

if command -v uuidgen >/dev/null 2>&1; then
    app_id="$(uuidgen | tr 'A-Z' 'a-z' | tr -d '-')"
else
    app_id="$(python3 -c 'import uuid; print(uuid.uuid4().hex)')"
fi
template_id="$(grep -o 'application id="[0-9a-f]*"' "$root/template/manifest.xml" | sed 's/.*id="//; s/"$//')"

mkdir -p "$dest"
for item in "$root"/template/*; do
    # skip local build output
    [ "$(basename "$item")" = "bin" ] || cp -R "$item" "$dest/"
done

mv "$dest/source/TemplateFaceApp.mc" "$dest/source/${class}App.mc"
mv "$dest/source/TemplateFaceView.mc" "$dest/source/${class}View.mc"

# Escape characters that are special on the right-hand side of sed's s///
display_sed="$(printf '%s' "$display" | sed 's/[&|\\]/\\&/g')"

find "$dest" -type f \( -name '*.mc' -o -name '*.xml' -o -name '*.jungle' -o -name '*.md' \) | while IFS= read -r file; do
    sed -e "s|TemplateFace|$class|g" \
        -e "s|Template Face|$display_sed|g" \
        -e "s|template-face|$name|g" \
        -e "s|$template_id|$app_id|g" \
        -e "s|= \.\./barrels/common/|= ../../barrels/common/|" \
        "$file" > "$file.tmp"
    mv "$file.tmp" "$file"
done

cat <<EOF
Created faces/$name ("$display", app ID $app_id).

Next:
  1. Design the face in faces/$name/source/${class}View.mc
  2. List the watches you tested in faces/$name/manifest.xml
  3. scripts/build.sh $name            build for every listed watch
  4. Add 1 to 3 screenshots to faces/$name/screenshots/ and fill in the README
  5. scripts/faces.py sync && scripts/faces.py check
EOF
