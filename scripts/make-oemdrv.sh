#!/bin/bash
# make-oemdrv.sh: wrap out/<id>-install.ks as ks.cfg on a tiny ISO labelled
# OEMDRV. Attach it as a second optical drive next to the Fedora Everything
# netinstall ISO and anaconda picks up the kickstart automatically.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$ROOT/distro.conf"
OUTDIR="${OUTDIR:-$ROOT/out}"
KS="$OUTDIR/$DISTRO_ID-install.ks"
[ -f "$KS" ] || OUTDIR="$OUTDIR" "$ROOT/scripts/build-ks.sh"
D="$(mktemp -d)"; trap 'rm -rf "$D"' EXIT
cp "$KS" "$D/ks.cfg"
ISO="$OUTDIR/$DISTRO_ID-$RELEASEVER-oemdrv.iso"
if command -v xorriso >/dev/null; then
    xorriso -as mkisofs -V OEMDRV -J -R -o "$ISO" "$D"
elif command -v genisoimage >/dev/null; then
    genisoimage -V OEMDRV -J -R -o "$ISO" "$D"
else
    mkisofs -V OEMDRV -J -R -o "$ISO" "$D"
fi
( cd "$OUTDIR" && sha256sum "$(basename "$ISO")" > "$(basename "$ISO").sha256" )
echo "wrote $ISO"
