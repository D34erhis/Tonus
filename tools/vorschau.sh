#!/bin/bash
# Zeichnet Bildschirme der App ohne Mac: Swift → SVG → PNG.
#
#   tools/vorschau.sh                      alle Bildschirme hell
#   tools/vorschau.sh "03,16" dunkel       nur Namen, die mit 03 oder 16 beginnen, dunkel
#   tools/vorschau.sh "05" höhe=1200       mit eigener Höhe in Punkt
#
# Braucht Swift, libsqlite3-dev, Node und Python (Pillow, fonttools, brotli).
# Ergebnis: tools/Vorschau/Werkzeug/out/*.png und bogen.png. Die Bilder entstehen mit einer eigenen
# Nachbildung von SwiftUI und mit anderen Schriften. Sie sind keine iPhone-Screenshots.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/tools/Vorschau/Werkzeug"
cd "$WORK"
[ -d node_modules ] || npm install --silent
[ -d fonts ] || { mkdir fonts; python3 fonts.py; }
( cd "$ROOT/tools/Vorschau" && swift build --product vorschau )
rm -rf out && mkdir out
"$ROOT/tools/Vorschau/.build/debug/vorschau" out metrics.json icons.json "$ROOT/Data" "$@"
node raster.js out "${SCALE:-1.5}"
python3 bogen.py bogen.png
echo "Fertig: $WORK/bogen.png"
