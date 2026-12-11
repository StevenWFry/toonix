#!/bin/bash
# build-netinst.sh: official Fedora Everything netinstall ISO + the Toonix
# kickstart, remastered with mkksiso (from lorax). Boots straight into the
# text installer, which asks only for the disk and the user account, then
# downloads and installs Toonix from the Fedora mirrors.
# Needs: lorax (mkksiso), curl. No root needed.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$ROOT/distro.conf"
OUTDIR="${OUTDIR:-$ROOT/out}"
CACHE="${CACHE:-$ROOT/.cache}"
mkdir -p "$OUTDIR" "$CACHE"
KS="$OUTDIR/$DISTRO_ID-install.ks"
[ -f "$KS" ] || OUTDIR="$OUTDIR" "$ROOT/scripts/build-ks.sh"

BASE="https://dl.fedoraproject.org/pub/fedora/linux/releases/$RELEASEVER/Everything/x86_64/iso"
listing=$(curl -fsSL "$BASE/")
SRC=$(grep -oE 'Fedora-Everything-netinst-x86_64-[0-9.-]+\.iso' <<<"$listing" | sort -uV | tail -1)
SUMS=$(grep -oE 'Fedora-Everything-[0-9.-]+-x86_64-CHECKSUM' <<<"$listing" | sort -uV | tail -1)
[ -n "$SRC" ] && [ -n "$SUMS" ] || { echo "can't find netinst ISO under $BASE" >&2; exit 1; }
echo "base ISO: $SRC"
[ -f "$CACHE/$SRC" ] || curl -fL --retry 3 -o "$CACHE/$SRC" "$BASE/$SRC"
curl -fsSL -o "$CACHE/$SUMS" "$BASE/$SUMS"
( cd "$CACHE" && grep -E "\($SRC\)" "$SUMS" | sha256sum -c - )

ISO="$OUTDIR/$DISTRO_ID-$RELEASEVER-netinst-x86_64.iso"
rm -f "$ISO"
mkksiso --ks "$KS" \
    -c "inst.text" \
    -R "Install Fedora" "Install $DISTRO_NAME" \
    -R "install Fedora" "install $DISTRO_NAME" \
    "$CACHE/$SRC" "$ISO"
( cd "$OUTDIR" && sha256sum "$(basename "$ISO")" > "$(basename "$ISO").sha256" )
echo "built $ISO ($(( $(stat -c %s "$ISO") / 1048576 )) MiB)"
