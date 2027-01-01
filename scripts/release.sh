#!/usr/bin/env bash
# Publishes the current version of one face as a GitHub release.
#
#   scripts/release.sh horizon            build, then publish release horizon-v<version>
#   scripts/release.sh horizon --dry-run  build and stage the files, publish nothing
#
# The version is the first entry in faces/<face>/CHANGELOG.md, and that entry
# becomes the release notes. Every watch in the manifest is rebuilt, and the
# files are named <face>-<version>-<watch>.prg. Versions below 1.0.0 are
# published as pre-releases.
#
# A release is never edited afterwards: to change anything, add a changelog
# entry with a new version and release again.
#
# Needs the GitHub CLI (gh), signed in with access to the repository.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

face="${1:-}"
dry_run=0
[ "${2:-}" = "--dry-run" ] && dry_run=1
if [ -z "$face" ] || [ ! -f "faces/$face/manifest.xml" ]; then
    sed -n '2,6p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 2
fi

version="$(python3 scripts/faces.py version "$face")"
tag="$face-v$version"
title="$(sed -n 's/^# //p' "faces/$face/README.md" | head -n 1)"

if [ "$dry_run" = "0" ]; then
    python3 scripts/faces.py check
    git fetch --quiet origin
    if ! git diff --quiet HEAD -- "faces/$face" barrels; then
        echo "error: faces/$face or barrels/ has uncommitted changes" >&2
        exit 1
    fi
    if ! git diff --quiet origin/main -- "faces/$face" barrels; then
        echo "error: faces/$face or barrels/ differs from origin/main; merge and pull first" >&2
        exit 1
    fi
    if [ -n "$(git ls-remote --tags origin "refs/tags/$tag")" ]; then
        echo "error: $tag is already released. Add a new version to faces/$face/CHANGELOG.md." >&2
        exit 1
    fi
fi

RELEASE=1 scripts/build.sh "$face"

# Stage the files under their release names
stage="dist/$tag"
mkdir -p "$stage"
rm -f "$stage"/*.prg
count=0
for watch in $(grep -o '<iq:product id="[^"]*"' "faces/$face/manifest.xml" | sed 's/.*id="//; s/"$//'); do
    cp "faces/$face/bin/$face-$watch.prg" "$stage/$face-$version-$watch.prg"
    count=$((count + 1))
done

# Release notes: this version's changelog entry, without its heading
notes="$stage/notes.md"
awk -v heading="## $version" '
    index($0, heading) == 1 { found = 1; next }
    found && /^## / { exit }
    found { print }
' "faces/$face/CHANGELOG.md" > "$notes"
cat >> "$notes" <<EOF

To install, find your watch in the [download table](https://github.com/Sukheth/open-watch-faces/tree/main/faces/$face#compatible-watches), download its file and copy it to the \`GARMIN/APPS\` folder on the watch over USB.
EOF

if [ "$dry_run" = "1" ]; then
    echo "Dry run: staged $count file(s) for $tag in $stage. Nothing published."
    exit 0
fi

flags=""
case "$version" in
    0.*) flags="--prerelease" ;;
esac
# shellcheck disable=SC2086
gh release create "$tag" "$stage"/*.prg \
    --target "$(git rev-parse origin/main)" \
    --title "$title $version" \
    --notes-file "$notes" $flags
echo "Published $title $version ($count files)."
