#!/bin/bash
# build-iso.sh: build the live ISO with livemedia-creator (no-virt mode).
# Run as root on a Fedora host/VM/privileged container matching RELEASEVER.
#   sudo dnf install lorax lorax-lmc-novirt anaconda-tui pykickstart
#   sudo ./scripts/build-iso.sh
# Output: out/<id>-<rel>-live-x86_64.iso
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$ROOT/distro.conf"
OUTDIR="${OUTDIR:-$ROOT/out}"
[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }

OUTDIR="$OUTDIR" "$ROOT/scripts/build-ks.sh"
KS="$OUTDIR/$DISTRO_ID-live.ks"
ISO="$DISTRO_ID-$RELEASEVER-live-x86_64.iso"
RES="${TMPDIR:-/var/tmp}/lmc-$DISTRO_ID"
rm -rf "$RES"

# Volume ID: ISO9660 limit is 32 chars, keep it simple.
VOLID="$(echo "${DISTRO_NAME}-${RELEASEVER}" | tr -c 'A-Za-z0-9_\n-' '_' | cut -c1-32)"

livemedia-creator \
    --make-iso --no-virt --iso-only \
    --ks "$KS" \
    --project "$DISTRO_NAME" \
    --releasever "$RELEASEVER" \
    --volid "$VOLID" \
    --iso-name "$ISO" \
    --resultdir "$RES" \
    --logfile "$OUTDIR/lmc.log" \
    --nomacboot \
    --compression xz \
    --compress-arg=-b --compress-arg=1M \
    --compress-arg=-Xbcj --compress-arg=x86

mv "$RES/$ISO" "$OUTDIR/$ISO"
( cd "$OUTDIR" && sha256sum "$ISO" > "$ISO.sha256" )
size=$(stat -c %s "$OUTDIR/$ISO")
echo "built $OUTDIR/$ISO ($((size / 1048576)) MiB)"
if [ "$size" -ge $((2 * 1024 * 1024 * 1024)) ]; then
    echo "WARNING: ISO is >= 2 GiB; GitHub Release assets must be under 2 GiB." >&2
    exit 3
fi
