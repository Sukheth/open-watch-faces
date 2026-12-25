#!/usr/bin/env bash
# Builds watch faces with strict type checking, once per watch listed in each manifest.
#
#   scripts/build.sh                 build every face and the template
#   scripts/build.sh meridian        build one face for all its watches
#   scripts/build.sh meridian fr965  build one face for specific watches
#   scripts/build.sh template        build the starter template
#
# Environment:
#   CIQ_SDK_HOME        Connect IQ SDK folder (default: the SDK Manager's active SDK)
#   CIQ_DEVELOPER_KEY   signing key (.der). Default: .keys/developer_key.der, created
#                       on first use. A generated key is fine for the simulator and
#                       for sideloading; store uploads need your own long-lived key.
#   RELEASE=1           strip debug information (-r)
#
# Output: <face>/bin/<face>-<watch>.prg
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

find_sdk() {
    if [ -n "${CIQ_SDK_HOME:-}" ]; then
        printf '%s' "${CIQ_SDK_HOME%/}"
        return
    fi
    local cfg
    for cfg in "$HOME/Library/Application Support/Garmin/ConnectIQ/current-sdk.cfg" \
               "$HOME/.Garmin/ConnectIQ/current-sdk.cfg"; do
        if [ -f "$cfg" ]; then
            local sdk
            sdk="$(tr -d '\r\n' < "$cfg")"
            printf '%s' "${sdk%/}"
            return
        fi
    done
}

sdk="$(find_sdk)"
if [ -z "$sdk" ] || [ ! -x "$sdk/bin/monkeyc" ]; then
    echo "error: Connect IQ SDK not found. Install it with Garmin's SDK Manager or set CIQ_SDK_HOME." >&2
    exit 2
fi

key="${CIQ_DEVELOPER_KEY:-$root/.keys/developer_key.der}"
if [ ! -f "$key" ]; then
    if [ -n "${CIQ_DEVELOPER_KEY:-}" ]; then
        echo "error: CIQ_DEVELOPER_KEY points to a missing file: $key" >&2
        exit 2
    fi
    echo "Generating a local signing key at .keys/developer_key.der (not committed)"
    mkdir -p "$root/.keys"
    openssl genrsa -out "$root/.keys/developer_key.pem" 4096 2>/dev/null &&
        openssl pkcs8 -topk8 -inform PEM -outform DER -nocrypt \
            -in "$root/.keys/developer_key.pem" -out "$key" || {
        echo "error: could not generate a signing key with openssl" >&2
        exit 2
    }
fi

# The compiler opens a window toolkit for image work; headless mode keeps it
# from hanging on machines without a display (CI, sandboxes).
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:-} -Djava.awt.headless=true"

target="${1:-all}"
[ $# -gt 0 ] && shift

projects=""
if [ "$target" = "all" ]; then
    for dir in "$root"/faces/*/ "$root/template/"; do
        [ -f "$dir/manifest.xml" ] && projects="$projects ${dir%/}"
    done
elif [ -f "$root/faces/$target/manifest.xml" ]; then
    projects="$root/faces/$target"
elif [ "$target" = "template" ]; then
    projects="$root/template"
elif [ -f "$target/manifest.xml" ]; then
    projects="$(cd "$target" && pwd)"
else
    echo "error: no face named '$target' (looked in faces/$target)" >&2
    exit 2
fi

flags="-l 3 -w"
[ "${RELEASE:-0}" = "1" ] && flags="$flags -r"

failed=""
built=0
for project in $projects; do
    name="$(basename "$project")"
    if [ $# -gt 0 ]; then
        devices="$*"
    else
        devices="$(grep -o '<iq:product id="[^"]*"' "$project/manifest.xml" | sed 's/.*id="//; s/"$//' | tr '\n' ' ')"
    fi
    if [ -z "$devices" ]; then
        echo "error: $name lists no products in manifest.xml" >&2
        failed="$failed $name"
        continue
    fi
    mkdir -p "$project/bin"
    for device in $devices; do
        out="$project/bin/$name-$device.prg"
        echo "==> $name for $device"
        # shellcheck disable=SC2086
        if "$sdk/bin/monkeyc" -f "$project/monkey.jungle" -d "$device" -o "$out" -y "$key" $flags; then
            built=$((built + 1))
        else
            failed="$failed $name:$device"
        fi
    done
done

echo
if [ -n "$failed" ]; then
    echo "FAILED:$failed"
    exit 1
fi
echo "Built $built target(s)."
