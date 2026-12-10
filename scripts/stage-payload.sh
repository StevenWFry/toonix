#!/bin/bash
# stage-payload.sh OUTDIR
# Copy overlay/ + artwork into OUTDIR, renamed per distro.conf.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:?usage: stage-payload.sh OUTDIR}"
# shellcheck source=../distro.conf
. "$ROOT/distro.conf"
SRC_ID=toonix
SRC_NAME=Toonix

rm -rf "$OUT"
mkdir -p "$OUT"
cp -a "$ROOT/overlay/." "$OUT/"
cp "$ROOT/distro.conf" "$OUT/distro.conf"

# Rename file and directory names (deepest first), then contents.
if [ "$DISTRO_ID" != "$SRC_ID" ] || [ "$DISTRO_NAME" != "$SRC_NAME" ]; then
    find "$OUT" -depth -name "*$SRC_ID*" | while read -r p; do
        mv "$p" "$(dirname "$p")/$(basename "$p" | sed "s/$SRC_ID/$DISTRO_ID/g")"
    done
    grep -rlI -e "$SRC_ID" -e "$SRC_NAME" "$OUT" --exclude=distro.conf | while read -r f; do
        sed -i "s/$SRC_NAME/$DISTRO_NAME/g; s/$SRC_ID/$DISTRO_ID/g" "$f"
    done
fi

# Artwork: regenerate with the right wordmark if Pillow is around,
# otherwise use the committed copies.
ART="$(mktemp -d)"
if python3 -c 'import PIL' 2>/dev/null; then
    python3 "$ROOT/tools/make-art.py" "$ART" "$DISTRO_ID" >/dev/null
else
    for f in "$ROOT"/branding/*; do cp "$f" "$ART/$(basename "$f" | sed "s/$SRC_ID/$DISTRO_ID/g")"; done
fi
install -d "$OUT/files/usr/share/backgrounds/$DISTRO_ID" "$OUT/files/usr/share/pixmaps"
cp "$ART"/*.jpg "$OUT/files/usr/share/backgrounds/$DISTRO_ID/"
cp "$ART"/*-logo* "$OUT/files/usr/share/pixmaps/"
rm -rf "$ART"
chmod 0755 "$OUT/apply.sh"
echo "$OUT"
