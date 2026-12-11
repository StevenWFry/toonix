#!/bin/bash
# make-test-iso.sh: CI-only. Same netinstall, but the installer questions are
# pre-answered (user "test", password "toonixtest", disk vda, encrypted) and it
# powers off at the end, so the workflow can install into a throwaway QEMU
# disk, unlock it, and screenshot the result.
# Never publish this ISO.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "$ROOT/distro.conf"
OUTDIR="${OUTDIR:-$ROOT/out}"
TEST="${TESTDIR:-$ROOT/test-out}"
mkdir -p "$TEST"
KS="$TEST/$DISTRO_ID-test.ks"
{
cat <<'PRE'
%pre
cat > /tmp/toonix-answers <<'ANS'
TUSER=test
TNAME='CI Test'
TEMAIL=ci@example.com
TPASS=toonixtest
THOST=toonix-ci
TDISK=vda
ANS
%end

PRE
awk '
  /^reboot$/ { print "poweroff"; next }
  /^bootloader / { print $0 " --append=\"console=tty0 console=ttyS0,115200 systemd.show_status=1\""; next }
  { print }' "$OUTDIR/$DISTRO_ID-install.ks"
} > "$KS"
# After boot, dump a short health report to the serial console for CI.
cat >> "$KS" <<'KSEOF'

%post
# Auto-login the test user so the screenshots show the actual desktop
install -d /etc/lightdm/lightdm.conf.d
printf '[Seat:*]\nautologin-user=test\nautologin-session=xfce\n' > /etc/lightdm/lightdm.conf.d/50-ci-autologin.conf
getent group autologin >/dev/null || groupadd -r autologin
gpasswd -a test autologin
cat > /usr/local/bin/ci-report <<'SCRIPT'
#!/bin/sh
sleep 45
echo "=== CI-REPORT ==="
head -3 /etc/os-release
echo "hostname: $(hostname)"
echo "--- failed units"
systemctl --failed --no-legend --plain
echo "--- default target: $(systemctl get-default)"
echo "--- lightdm: $(systemctl is-active lightdm)"
echo "--- session: $(loginctl list-sessions --no-legend | tr -s ' ' | head -3)"
echo "--- xfce4-panel running: $(pgrep -c xfce4-panel)"
echo "--- dock launchers: $(ls /home/test/.config/xfce4/panel/launcher-*/*.desktop 2>/dev/null | wc -l)"
echo "--- root fs: $(findmnt -no SOURCE /) / crypt: $(lsblk -no TYPE | grep -c crypt)"
echo "--- git: $(runuser -u test -- git config --global user.email)"
for u in $(systemctl --failed --no-legend --plain | cut -d" " -f1); do
  echo "--- journal $u"; journalctl -b -u "$u" --no-pager | tail -8
done
echo "--- AVC denials: $(journalctl -b _TRANSPORT=audit --no-pager | grep -c avc)"
journalctl -b _TRANSPORT=audit --no-pager | grep avc | head -10
echo "=== END CI-REPORT ==="
SCRIPT
chmod 0755 /usr/local/bin/ci-report
cat > /etc/systemd/system/ci-report.service <<'UNIT'
[Unit]
Description=CI health report on ttyS0
After=graphical.target
[Service]
Type=oneshot
StandardOutput=tty
TTYPath=/dev/ttyS0
ExecStart=/usr/local/bin/ci-report
[Install]
WantedBy=graphical.target
UNIT
systemctl enable ci-report.service
%end
KSEOF
# (no ksvalidator here: the %include files only exist at install time)
SRC=$(ls "${CACHE:-$ROOT/.cache}"/Fedora-Everything-netinst-x86_64-*.iso | sort -V | tail -1)
rm -f "$TEST/$DISTRO_ID-test.iso"
mkksiso --ks "$KS" -c "inst.text console=tty0" "$SRC" "$TEST/$DISTRO_ID-test.iso"
echo "test ISO: $TEST/$DISTRO_ID-test.iso"
