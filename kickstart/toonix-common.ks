# toonix-common.ks: shared by the live ISO and the network install.
# Do not feed this file to anaconda directly; scripts/build-ks.sh flattens it
# and embeds the overlay/ payload. @RELEASEVER@ is substituted at build time.

lang en_CA.UTF-8 --addsupport=fr_CA.UTF-8
keyboard --vckeymap=us --xlayouts='us','ca'
timezone America/Toronto --utc
selinux --enforcing
firewall --enabled --service=mdns
network --bootproto=dhcp --device=link --activate

url --mirrorlist="https://mirrors.fedoraproject.org/mirrorlist?repo=fedora-@RELEASEVER@&arch=$basearch"
repo --name=updates --mirrorlist="https://mirrors.fedoraproject.org/mirrorlist?repo=updates-released-f@RELEASEVER@&arch=$basearch"

%packages
# Desktop: Xfce on X11 (see README "Why Xfce")
@^xfce-desktop-environment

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
