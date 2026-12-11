#!/bin/bash
# apply.sh: apply Toonix branding and VM tuning to a Fedora system.
#
# Two ways it runs:
#   1. Embedded in the kickstart %post (TOONIX_STAGE=image), inside the
#      target chroot while the ISO or install is being built.
#   2. By hand on an existing Fedora Xfce install:
#        sudo ./overlay/apply.sh --with-packages
#      (--with-packages also installs the Toonix package set first.)
#
# Idempotent. Run from the directory layout in the repo, or from the
# payload that build-ks.sh embeds (same layout).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILES="$HERE/files"
STAGE="${TOONIX_STAGE:-live-system}"
WITH_PACKAGES=no
[ "${1:-}" = "--with-packages" ] && WITH_PACKAGES=yes

[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }

# Defaults; distro.conf (repo root, or baked into the payload) overrides.
DISTRO_NAME="Toonix"
DISTRO_ID="toonix"
DISTRO_CODENAME="Double-Double"
DISTRO_VARIANT="VirtualBox Edition"
DISTRO_HOME_URL="https://github.com/StevenWFry/toonix"
[ -r "$HERE/distro.conf" ] && . "$HERE/distro.conf"
[ -r "$HERE/../distro.conf" ] && . "$HERE/../distro.conf"
REL="$(rpm -E %fedora)"

log() { echo "[toonix-apply] $*"; }

# --- 0. packages (manual mode only) ------------------------------------
if [ "$WITH_PACKAGES" = yes ]; then
    KS="${TOONIX_KS:-$HERE/../kickstart/toonix-common.ks}"
    [ -r "$KS" ] || { echo "can't find $KS" >&2; exit 1; }
    mapfile -t PKGS < <(awk '/^%packages/{p=1;next} /^%end/{p=0} p && $0 !~ /^[#-]/ && NF {print $1}' "$KS" | grep -v '^@')
    mapfile -t DROP < <(awk '/^%packages/{p=1;next} /^%end/{p=0} p && /^-/ {sub(/^-/,"",$1); print $1}' "$KS")
    log "installing ${#PKGS[@]} packages"
    dnf -y install "${PKGS[@]}"
    log "swapping fedora-logos for generic-logos"
    dnf -y swap fedora-logos generic-logos --allowerasing || log "logo swap skipped"
    for p in "${DROP[@]}"; do rpm -q "$p" >/dev/null 2>&1 && dnf -y remove "$p" || true; done
fi

# --- 0b. release swap (best effort, BEFORE our files) ------------------
# fedora-release -> generic-release keeps trademarks out of a redistributed
# image. Runs first, because generic-release owns /etc/os-release and
# /etc/issue and would overwrite ours. Allowed to fail.
if [ "$STAGE" = image ] && rpm -q fedora-release-common >/dev/null 2>&1; then
    if dnf -y swap fedora-release-common generic-release --allowerasing >/dev/null 2>&1; then
        log "swapped fedora-release-common -> generic-release"
    else
        log "release swap skipped (keeping fedora-release; os-release is still ours)"
    fi
fi

# --- 1. files ------------------------------------------------------------
log "installing files"
# Back up any package-owned file we are about to replace, once.
while IFS= read -r -d '' f; do
    dst="/${f#"$FILES"/}"
    if [ -e "$dst" ] && [ ! -e "$dst.pre-$DISTRO_ID" ] && rpm -qf "$dst" >/dev/null 2>&1; then
        cp -a "$dst" "$dst.pre-$DISTRO_ID"
    fi
done < <(find "$FILES" -type f -print0)
# install(1), not cp -a: new files get the SELinux label policy says they
# should have, instead of inheriting the temp dir's label.
INSTALLED=()
while IFS= read -r -d '' f; do
    rel="${f#"$FILES"/}"
    install -D -m "$(stat -c %a "$f")" "$f" "/$rel"
    INSTALLED+=("/$rel")
done < <(find "$FILES" -type f -print0)
if command -v restorecon >/dev/null && selinuxenabled 2>/dev/null; then
    restorecon -F "${INSTALLED[@]}" || true
fi
chmod 0755 "/usr/libexec/$DISTRO_ID/firstboot" "/usr/bin/$DISTRO_ID-doctor"
sed -i "s/@RELEASEVER@/$REL/g" /etc/containers/toolbox.conf

# --- 2. identity ---------------------------------------------------------
log "writing os-release"
install -d /etc/$DISTRO_ID
if [ -r "$HERE/distro.conf" ]; then install -m 0644 "$HERE/distro.conf" "/etc/$DISTRO_ID/distro.conf"
elif [ -r "$HERE/../distro.conf" ]; then install -m 0644 "$HERE/../distro.conf" "/etc/$DISTRO_ID/distro.conf"; fi
chmod 0755 "/usr/libexec/$DISTRO_ID/identity"
"/usr/libexec/$DISTRO_ID/identity"
echo "$DISTRO_NAME release $REL ($DISTRO_CODENAME)" > "/etc/system-release.$DISTRO_ID"

# --- 3. icons ------------------------------------------------------------
for px in 48 128 256; do
    install -Dm0644 "/usr/share/pixmaps/$DISTRO_ID-logo-$px.png" \
        "/usr/share/icons/hicolor/${px}x${px}/apps/$DISTRO_ID-logo.png"
done
install -Dm0644 "/usr/share/pixmaps/$DISTRO_ID-logo.svg" \
    "/usr/share/icons/hicolor/scalable/apps/$DISTRO_ID-logo.svg"
gtk-update-icon-cache -q -f /usr/share/icons/hicolor 2>/dev/null || true

# --- 4. Xfce defaults (system-wide; users can still change them) ----------
log "xfce defaults"
XFC=/etc/xdg/xfce4/xfconf/xfce-perchannel-xml
mkdir -p "$XFC"
WALL="/usr/share/backgrounds/$DISTRO_ID/$DISTRO_ID-1920x1080.jpg"
{
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<channel name="xfce4-desktop" version="1.0">'
    echo '  <property name="backdrop" type="empty">'
    echo '    <property name="screen0" type="empty">'
    for mon in monitorVirtual-1 monitorVirtual1 monitor0 monitorVGA-1 monitorDP-1 monitorHDMI-1 monitoreDP-1; do
        echo "      <property name=\"$mon\" type=\"empty\">"
        for ws in 0 1 2 3; do
            echo "        <property name=\"workspace$ws\" type=\"empty\">"
            echo "          <property name=\"last-image\" type=\"string\" value=\"$WALL\"/>"
            echo '          <property name="image-style" type="int" value="5"/>'
            echo '        </property>'
        done
        echo '      </property>'
    done
    echo '    </property>'
    echo '  </property>'
    echo '</channel>'
} > "$XFC/xfce4-desktop.xml"

# Compositing off: in a VM without host 3D every composited frame is drawn
# by the CPU (llvmpipe). Turn it back on if you enable 3D and like shadows.
cat > "$XFC/xfwm4.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
    <property name="workspace_count" type="int" value="2"/>
    <property name="box_move" type="bool" value="false"/>
    <!-- Drag a window to a screen edge to tile it (half/quarter) instead
         of flipping to the next workspace -->
    <property name="tile_on_move" type="bool" value="true"/>
    <property name="wrap_windows" type="bool" value="false"/>
    <property name="snap_to_border" type="bool" value="true"/>
  </property>
</channel>
EOF

cat > "$XFC/xsettings.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Adwaita-dark"/>
    <property name="EnableEventSounds" type="bool" value="false"/>
    <property name="EnableInputFeedbackSounds" type="bool" value="false"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="CursorBlink" type="bool" value="false"/>
  </property>
</channel>
EOF

# Super+Arrow tiling. Edit Fedora's shortcut defaults in place (replacing the
# file would wipe every other default shortcut).
KS_XML="$XFC/xfce4-keyboard-shortcuts.xml"
if [ -f "$KS_XML" ] && command -v python3 >/dev/null; then
    python3 -I - "$KS_XML" <<'PY'
import sys, xml.etree.ElementTree as ET
path = sys.argv[1]
tree = ET.parse(path); root = tree.getroot()
xfwm = root.find("./property[@name='xfwm4']")
if xfwm is None:
    xfwm = ET.SubElement(root, "property", name="xfwm4", type="empty")
custom = xfwm.find("./property[@name='custom']")
if custom is None:
    custom = ET.SubElement(xfwm, "property", name="custom", type="empty")
want = {"<Super>Left": "tile_left_key", "<Super>Right": "tile_right_key",
        "<Super>Up": "maximize_window_key", "<Super>Down": "tile_down_key"}
cmds = root.find("./property[@name='commands']/property[@name='custom']")
for key, action in want.items():
    for parent in (custom, cmds):
        if parent is None:
            continue
        for old in parent.findall("./property"):
            if old.get("name") == key:
                parent.remove(old)
    ET.SubElement(custom, "property", name=key, type="string", value=action)
tree.write(path, encoding="UTF-8", xml_declaration=True)
PY
fi

# Ptyxis as the default terminal for "Open Terminal Here" and Ctrl+Alt+T
mkdir -p /etc/xdg/xfce4
cat > /etc/xdg/xfce4/helpers.rc <<'EOF'
TerminalEmulator=ptyxis
WebBrowser=librewolf
FileManager=thunar
EOF

# Greeter: Fedora's /etc/lightdm/lightdm-gtk-greeter.conf sets its own
# background and theme, which beat any conf.d drop-in. Edit it in place.
GC=/etc/lightdm/lightdm-gtk-greeter.conf
if [ -f "$GC" ]; then
    sed -i -E '/^#?\s*(background|theme-name|default-user-image)\s*=/d' "$GC"
    grep -q '^\[greeter\]' "$GC" || echo '[greeter]' >> "$GC"
    sed -i "/^\[greeter\]/a background=$WALL\ntheme-name=Adwaita-dark\ndefault-user-image=/usr/share/pixmaps/$DISTRO_ID-logo-256.png" "$GC"
fi

# --- 5. bootloader naming -------------------------------------------------
if [ -f /etc/default/grub ]; then
    sed -i "s/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR=\"$DISTRO_NAME\"/" /etc/default/grub
    grep -q '^GRUB_DISTRIBUTOR=' /etc/default/grub || echo "GRUB_DISTRIBUTOR=\"$DISTRO_NAME\"" >> /etc/default/grub
    sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=2/' /etc/default/grub
fi
# Existing BLS entries were titled from Fedora's os-release before we ran.
for e in /boot/loader/entries/*.conf; do
    [ -f "$e" ] || continue
    kver=$(awk '/^version /{print $2}' "$e")
    case "$e" in *rescue*) t="$DISTRO_NAME rescue ($kver)";; *) t="$DISTRO_NAME ($kver)";; esac
    sed -i "s/^title .*/title $t/" "$e"
done

# --- 6. services ----------------------------------------------------------
log "services"
systemctl enable "$DISTRO_ID-firstboot.service" "$DISTRO_ID-identity.service" "$DISTRO_ID-identity.path"
systemctl enable vboxservice.service 2>/dev/null || log "vboxservice unit not found (ok off VirtualBox builds)"
systemctl enable tuned.service 2>/dev/null || true
systemctl enable lightdm.service 2>/dev/null || log "lightdm unit not found"
systemctl set-default graphical.target

# --- 8. SELinux labels when built on a non-SELinux host -------------------
# CI builds run in a container on an Ubuntu runner where SELinux is off, so
# anaconda cannot label the image. setfiles with an explicit policy (-c)
# works without a loaded policy, the same trick osbuild/mkosi use.
if [ "$STAGE" = image ] && ! selinuxenabled 2>/dev/null; then
    pol=$(ls /etc/selinux/targeted/policy/policy.* 2>/dev/null | sort -V | tail -1)
    fc=/etc/selinux/targeted/contexts/files/file_contexts
    if [ -n "$pol" ] && [ -f "$fc" ]; then
        log "host SELinux is off: labelling image with $pol"
        setfiles -F -e /proc -e /sys -e /dev -e /run -c "$pol" "$fc" / \
            || { log "setfiles failed; forcing relabel on first boot"; touch /.autorelabel; }
    fi
fi

log "done: $(. /etc/os-release; echo "$PRETTY_NAME")"
