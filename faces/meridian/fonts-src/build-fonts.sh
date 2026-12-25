#!/usr/bin/env bash
# Regenerates this face's bitmap fonts from the source TTF.
# Run from anywhere: faces/meridian/fonts-src/build-fonts.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
ttf="$here/SquadaOne-Regular.ttf"
out="$here/../resources/fonts"
gen="$root/scripts/gen_font.py"

caps="ABCDEFGHIJKLMNOPQRSTUVWXYZ"
digits="0123456789"

python3 "$gen" --ttf "$ttf" --out "$out/block_big"   --cap-height 112 --chars "$digits"
python3 "$gen" --ttf "$ttf" --out "$out/block_med"   --cap-height 34  --chars "$digits$caps:/-% "
python3 "$gen" --ttf "$ttf" --out "$out/block_small" --cap-height 26  --chars "$digits$caps:/-% "
python3 "$gen" --ttf "$ttf" --out "$out/block_tiny"  --cap-height 18  --chars "VO2" --reference "V"
