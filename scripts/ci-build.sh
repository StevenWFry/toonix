#!/bin/bash
# ci-build.sh: runs inside a privileged Fedora container (GitHub Actions).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dnf -y install lorax lorax-lmc-novirt anaconda-tui pykickstart xorriso python3-pillow policycoreutils mtools dosfstools isomd5sum curl
"$ROOT/scripts/build-ks.sh"
"$ROOT/scripts/make-oemdrv.sh"
"$ROOT/scripts/build-netinst.sh"
"$ROOT/scripts/make-test-iso.sh"
. "$ROOT/distro.conf"
if [ "${BUILD_LIVE:-no}" = yes ]; then "$ROOT/scripts/build-iso.sh"; fi
ls -la "$ROOT/out"
