**Files**

- `*-x86_64.iso`: live ISO. Boot it, try it, click "Install to Hard Drive".
- `*-oemdrv.iso`: tiny kickstart disc. Attach it next to the official Fedora Everything netinstall ISO for a network install that comes out as this distro.
- `*-install.ks`: the same kickstart, for `inst.ks=<url>` on real hardware.
- `*.sha256`: checksums.

First boot of an installed system pulls LibreWolf (default browser) and KeePassXC from Flathub. Chrome and Bitwarden are opt-in via `/etc/<id>/firstboot.conf`. Log: `/var/log/<id>-firstboot.log`.

Recommended VirtualBox settings and Hyper-V notes: see the README.
