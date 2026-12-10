#!/bin/bash
# apply-local.sh: turn an EXISTING Fedora (Xfce recommended) install into
# Toonix in place: installs the package set, branding and tuning.
#   sudo ./scripts/apply-local.sh
# Read overlay/apply.sh first; it replaces /etc/os-release and Xfce defaults
# (originals are kept as *.pre-<id>).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
dnf -y install python3-pillow >/dev/null 2>&1 || true
P="$(mktemp -d)"; trap 'rm -rf "$P"' EXIT
"$ROOT/scripts/stage-payload.sh" "$P/payload" >/dev/null
TOONIX_KS="$ROOT/kickstart/toonix-common.ks" "$P/payload/apply.sh" --with-packages
echo "Reboot, then run: sudo systemctl start toonix-firstboot (or just reboot again)."
