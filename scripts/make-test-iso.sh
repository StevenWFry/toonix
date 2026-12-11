#!/bin/bash
# make-test-iso.sh: CI-only. Same netinstall, but the kickstart is made fully
# unattended (wipes the disk, creates user "test"/"test", powers off) so the
# workflow can install into a throwaway QEMU disk and screenshot the result.
# Never publish this ISO.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$ROOT/distro.conf"
OUTDIR="${OUTDIR:-$ROOT/out}"
TEST="${TESTDIR:-$ROOT/test-out}"
mkdir -p "$TEST"
KS="$TEST/$DISTRO_ID-test.ks"
awk '
  /^text$/ { print; print "zerombr"; print "clearpart --all --initlabel"; print "autopart --type=btrfs";
             print "user --name=test --password=test --plaintext --groups=wheel"; next }
  /^reboot$/ { print "poweroff"; next }
  /^bootloader / { print $0 " --append=\"console=tty0 console=ttyS0,115200 systemd.show_status=1\""; next }
  { print }' "$OUTDIR/$DISTRO_ID-install.ks" > "$KS"
command -v ksvalidator >/dev/null && ksvalidator -v "F$RELEASEVER" "$KS"
SRC=$(ls "${CACHE:-$ROOT/.cache}"/Fedora-Everything-netinst-x86_64-*.iso | sort -V | tail -1)
rm -f "$TEST/$DISTRO_ID-test.iso"
mkksiso --ks "$KS" -c "inst.text console=tty0" "$SRC" "$TEST/$DISTRO_ID-test.iso"
echo "test ISO: $TEST/$DISTRO_ID-test.iso"
