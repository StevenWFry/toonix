# toonix-common.ks: shared by the live ISO and the network install.
# Do not feed this file to anaconda directly; scripts/build-ks.sh flattens it
# and embeds the overlay/ payload. @RELEASEVER@ is substituted at build time.

lang en_CA.UTF-8 --addsupport=fr_CA.UTF-8
keyboard --vckeymap=us --xlayouts='us','ca'
timezone America/Toronto --utc
selinux --enforcing
firewall --enabled --service=mdns
network --bootproto=dhcp --device=link --activate
# Boot to the graphical login. Anaconda only does this on its own when a
# whole desktop environment is selected, and Toonix picks groups instead.
xconfig --startxonboot

url --mirrorlist="https://mirrors.fedoraproject.org/mirrorlist?repo=fedora-@RELEASEVER@&arch=$basearch"
repo --name=updates --mirrorlist="https://mirrors.fedoraproject.org/mirrorlist?repo=updates-released-f@RELEASEVER@&arch=$basearch"

%packages
# Desktop: Xfce on X11 (see README "Why Xfce"). Built from groups instead of
# the full Xfce environment so the default app pile (mail, IM, torrents,
# media players, office, printing, input methods) never gets in.
@core
@standard
@base-x
@fonts
@hardware-support
@multimedia
@networkmanager-submodules
@xfce-desktop
lightdm
lightdm-gtk
network-manager-applet
xfce4-pulseaudio-plugin
xfce4-screenshooter
xfce4-notifyd
xfce4-whiskermenu-plugin
pavucontrol
# Look and feel (all from Fedora repos)
adw-gtk3-theme
arc-theme
papirus-icon-theme
rsms-inter-fonts
jetbrains-mono-fonts

# Branding: Fedora trademark guidelines require the logos to go
-fedora-logos
-fedora-logos-httpd
generic-logos
generic-logos-httpd

# VirtualBox guest support (modules are in-tree; this is the userspace:
# VBoxService, VBoxClient for clipboard/resize/drag-and-drop, mount.vboxsf)
virtualbox-guest-additions
-open-vm-tools
-open-vm-tools-desktop
-qemu-guest-agent
-spice-vdagent
-hyperv-daemons

# Trim: the Xfce defaults pull in a lot that a VM workstation doesn't need,
# and the live ISO has to stay under GitHub's 2 GiB per-asset limit.
-qemu-user-static*
-gstreamer1-plugins-good-qt6
-python3-pyside6
-dnfdragora*
-claws-mail*
-pidgin
-transmission*
-geany*
-asunder
-parole
-xfburn
-hplip*
-gutenprint*
-sane-backends-drivers-*
-ibus-anthy*
-ibus-hangul
-ibus-libpinyin
-ibus-chewing
-ibus-table-chinese*
-ibus-typing-booster
-ibus-m17n
-kasumi*
-default-fonts-cjk-*
-orca
-brltty
-braille-printer-app
-abrt*
-minicom
-mcelog
-initial-setup*
-nodejs22-docs
-nodejs22-full-i18n
# Big firmware for hardware a VM never has; first boot on bare metal puts it back
-nvidia-gpu-firmware
-qcom-wwan-firmware
-intel-npu-firmware
-intel-vsc-firmware

-qt6-*

# Steve's apps (Chrome and Bitwarden arrive at first boot, see README)
ptyxis
xfce4-terminal
mousepad
thunar
thunar-archive-plugin
thunar-volman
tumbler
file-roller
flatpak

# Tuning
tuned

# Admin and agent tooling: X11 automation hooks that desktop agents rely on
xdotool
xclip
xsel
wmctrl
xprop
xwininfo
git
vim-enhanced
tmux
htop
fastfetch
toolbox
podman
python3-pip
nodejs
npm
jq
glx-utils
bash-completion

# Locales and spelling
langpacks-en
langpacks-fr
hunspell-en
hunspell-fr
%end
