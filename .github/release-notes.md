**Files**

- `*-netinst-x86_64.iso`: boot it, pick a disk, create a user. The text installer downloads and installs everything (needs internet).
- `*-oemdrv.iso`: tiny kickstart disc. Attach it next to the official Fedora Everything netinstall ISO instead.
- `*-install.ks`: the kickstart itself, for `inst.ks=<url>` on real hardware.
- `*.sha256`: checksums.

This build passed an unattended install test in QEMU (screenshots in the run's `boot-test` artifact).

First boot of an installed system pulls LibreWolf (default browser) and KeePassXC from Flathub. Chrome and Bitwarden are opt-in via `/etc/<id>/firstboot.conf`.

Recommended VirtualBox settings and Hyper-V notes: see the README.
