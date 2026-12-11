<p align="center"><img src="branding/toonix-logo-128.png" alt="Toonix logo" width="96"></p>

# Toonix

A Canadian-flavoured Fedora remix, tuned to run well as a VirtualBox guest
on a Windows host that has to keep Hyper-V installed. It still installs on
real hardware; it just doesn't apologize for being a VM first.

- **Base:** Fedora 45 (package mode, `dnf`, RHEL-adjacent muscle memory intact)
- **Desktop:** Xfce on X11, compositing off by default
- **Apps:** LibreWolf, KeePassXC, Ptyxis (plus xfce4-terminal), Mousepad, Thunar. Leans away from big US vendors; Chrome and Bitwarden are opt-in
- **Agent-ready:** X11 with `xdotool`, `xclip`, `wmctrl`, `xprop`, Node, Python, Podman, Toolbox
- **Canadian bits:** `en_CA.UTF-8` with `fr_CA` support, US + Canadian French layouts, `America/Toronto`, maple leaf, and a `sorry` command that re-runs your last command with sudo
- **Name:** placeholder. Change it in [`distro.conf`](distro.conf) and every file, path and ISO follows.

![wallpaper](branding/toonix-1920x1080.jpg)

---

## 1. Why your current VM is slow (fix this first)

A new distro won't help much if the host is the bottleneck, and with Hyper-V
installed the host is usually the bottleneck.

When the Windows hypervisor is running, VirtualBox can't use VT-x/AMD-V
directly. It falls back to the **Windows Hypervisor Platform** API ("NEM",
the little green turtle in the VM window's status bar). Every VM exit takes
a detour through Hyper-V, so CPU-heavy and I/O-heavy work both get slower.
On top of that, GNOME's compositor on a VMSVGA adapter without host 3D is
rendered entirely by the CPU (llvmpipe), which is how you get a 6-vCPU,
12 GB VM that feels like a 2009 netbook.

### Checks to run on the work PC

**Windows side** (normal PowerShell; more detail as Administrator). Read-only
unless you pass `-Apply`:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\host\Check-ToonixHost.ps1                     # host: hypervisor, VBS/HVCI, VBox version
.\host\Check-ToonixHost.ps1 -VMName "<vm-name>" # + VM settings and the VBox.log engine lines
```

What to look for:

| Result | Meaning | Next step |
|---|---|---|
| `HypervisorPresent: True` and VBox.log shows `NEM:` lines | VM is on Hyper-V's API | Expected with Hyper-V. Apply the VM settings below; it's the main lever you have. |
| `Memory Integrity (HVCI)` running | Extra overhead on every exit | Usually enforced by policy at work. Ask IT, don't just flip it. |
| VirtualBox older than 7.2 | Older NEM path, no AVX/AVX2 for guests | Upgrade to the current 7.2.x. |
| `cpus` greater than physical cores | Oversubscribed vCPUs hurt more under NEM | Drop to 4 vCPUs and compare. |
| No Defender exclusion for the VM folder | Every disk write gets scanned | Ask IT for a path exclusion on `VirtualBox VMs`. |

**Guest side** (inside the existing Fedora VM; works on any Fedora/RHEL guest,
no root needed):

```bash
curl -fsSLO https://raw.githubusercontent.com/StevenWFry/toonix/main/overlay/files/usr/bin/toonix-doctor
bash toonix-doctor
```

The two lines that matter most: `renderer:` (`llvmpipe` means no host 3D, so
any compositor is burning CPU) and `clocksource:` (anything other than
`kvm-clock` or `tsc` means the paravirt interface is wrong).

### Recommended VM settings

| Setting | Value | Why |
|---|---|---|
| vCPUs | 4 (never more than physical cores) | Under NEM, more vCPUs often means more contention, not more speed. Benchmark 4 vs 6. |
| RAM | 8 GB (12 is fine) | Xfce + Chrome + Electron apps fit comfortably in 8. |
| Chipset | ICH9 | Modern defaults, fine for Linux. |
| Paravirtualization | Default (KVM for Linux guests) | Gives the guest `kvm-clock`. |
| Nested VT-x | Off | Nested virt under NEM is pain on pain. |
| Graphics | VMSVGA, 128 MB | 256 MB buys nothing for a 2D desktop. |
| 3D acceleration | Try **on**; if you see glitches, turn it off | VirtualBox 7.2 reworked 3D; when it works, Chrome and Electron get much smoother. With it off, Toonix's compositing-off default keeps things usable. |
| Disk | SATA (AHCI) or NVMe, **Solid-state Drive** ticked, **Use Host I/O Cache** on | SSD flag lets Toonix pick the `none` scheduler; host cache softens NEM's I/O cost. |
| Network | Paravirtualized Network (virtio-net) | Much cheaper than emulated Intel NICs. |
| Audio | Off unless you need it | Audio emulation is surprisingly expensive under NEM. |
| USB | USB 3.0 (xHCI), pointing device USB tablet | |
| Clipboard / drag-and-drop | Bidirectional | Handled by the guest's VBoxClient. |

`Check-ToonixHost.ps1 -VMName "<vm>" -Apply [-Enable3D] [-DisableAudio]` sets
all of the above except vCPU, RAM and the SSD checkbox (VM must be off).

Host power plan on **High performance** or **Best performance** also helps
more than it should. Seriously, Windows, a hypervisor on "Balanced" is like
putting snow tires on a Zamboni and wondering why it's sluggish.

---

## 2. What's in it, and why

### Why Xfce, not GNOME or Plasma

| | Xfce (chosen) | KDE Plasma 6 | GNOME | Cinnamon |
|---|---|---|---|---|
| Session in Fedora 45 | X11 | Wayland only | Wayland only | X11 |
| Can run with no compositor | Yes | No | No | No (Muffin always composites) |
| Idle RAM | lowest | medium | highest | medium |
| Works with X11 desktop-automation tools (`xdotool`, screenshots, input) | Yes | Limited (Wayland) | Limited (Wayland) | Yes |
| VBoxClient clipboard/resize | Mature on X11 | Improving on Wayland | Improving on Wayland | Mature on X11 |

The deciding factor is the combination of **no host 3D** (what you get by
default under NEM) and **desktop AI agents**. Without 3D, every composited
frame is drawn by the CPU, and Xfce is the only one of these you can run with
compositing fully off. Many desktop agents drive the screen with X11 tools
because Wayland deliberately blocks one app from reading or controlling
another's windows, which is lovely for security and less lovely when that's
the agent's whole job.

If you later get reliable 3D and don't need X11 automation, Plasma is the
nicer desktop. Swap `@^xfce-desktop-environment` for `@^kde-desktop-environment`
in `kickstart/toonix-common.ks`.

### Terminal: Ptyxis instead of Tabby

Tabby is an Electron app with its own renderer: a whole Chromium to draw text.
In a VM without 3D that's the worst-case workload. **Ptyxis** is Fedora
Workstation's default terminal (GTK4/VTE, in the official repos, so no
third-party repo to babysit) and it's container-aware: Toolbox and Podman
containers show up as profiles. That fits a RHEL shop: `toolbox create
--distro rhel --release 10.1` and you have a RHEL userspace in a tab.
xfce4-terminal is also installed as the lightweight fallback.

Ghostty and WezTerm are good terminals, but both are COPR-only on Fedora and
both want a GPU, which this VM doesn't have.

### Apps and where they come from

| App | Source | When |
|---|---|---|
| Ptyxis, xfce4-terminal, Mousepad, Thunar (+ archive plugin) | Fedora repos | In the ISO |
| LibreWolf (default browser) | Flathub (`io.gitlab.librewolf-community`) | First boot |
| KeePassXC | Flathub (`org.keepassxc.KeePassXC`) | First boot |
| Bitwarden, Google Chrome | Flathub / Google's repo | First boot, only with `INSTALL_BITWARDEN=yes` / `INSTALL_CHROME=yes` |
| Anything else | `EXTRA_RPMS` / `EXTRA_FLATPAKS` in `/etc/toonix/firstboot.conf` | First boot |

LibreWolf (a community-built, privacy-hardened Firefox) is the default
browser and KeePassXC (community-developed) holds the passwords, to keep
the dependence on big US vendors down. Both come from Flathub at first
boot, which keeps Qt out of the ISO and keeps them updated independently
of Fedora. Chrome's licence doesn't allow redistribution, which is another
reason nothing proprietary is baked into the published ISOs.

One known wrinkle: the KeePassXC browser extension talks to the desktop
app over native messaging, which is fiddly between two Flatpaks. If you
want autofill in LibreWolf, follow KeePassXC's Flatpak browser-integration
notes, or install KeePassXC as an RPM instead (`EXTRA_RPMS=keepassxc`,
which pulls in Qt). Same reason the Fedora logos are swapped for
`generic-logos`.

### What's deliberately not included

Toonix builds Xfce from its core groups instead of the full Xfce spin, so
there's no mail client, IM, torrent client, media player, disc burner,
office suite, printer drivers, Asian input methods, or graphical package
manager (`dnfdragora` alone drags in the entire Qt6 stack), and no Firefox
(LibreWolf replaces it). Want something back? Add it to `kickstart/toonix-common.ks` or
`EXTRA_RPMS` in `/etc/toonix/firstboot.conf`.

### Look and feel

Polished, but nothing that costs frames: compositing stays off, so no
shadows or transparency, just a clean flat theme.

- **Theme:** adw-gtk3-dark (the GNOME/libadwaita look, for GTK3 apps) with
  a maple-red accent, Arc-Dark window borders, Papirus-Dark icons
- **Fonts:** Inter for the UI, JetBrains Mono for terminals and code
- **Layout:** slim top bar (Whisker menu with the Toonix leaf, centred
  clock, tray, volume, session menu) and an autohiding bottom dock
  (terminal, files, LibreWolf, KeePassXC, editor, open windows)
- **Desktop:** the aurora/loon wallpaper, no desktop icons
- **Login screen:** same theme, fonts and wallpaper
- libadwaita apps such as Ptyxis follow along (dark, red accent) via dconf

All of it comes from Fedora's repos and lives in `overlay/apply.sh`.
It's set as the system default, so you can still change anything per user.

### VM tuning applied

- Xfce compositing off, dark theme, event sounds off
- `virtualbox-guest-additions` userspace (the kernel modules are already in Fedora's kernel); other hypervisors' agents removed
- `tuned` with the `virtual-guest` profile on first boot (only when virtualized)
- `none` I/O scheduler on non-rotational disks; NMI watchdog off
- ModemManager and Bluetooth disabled when virtualized
- Human users added to `vboxsf` so shared folders just work
- `toonix-doctor` for read-only health checks

---

## 3. Getting it

The installer asks five questions and gets out of the way:

```
   ▲  Toonix installer

   Username: steve
   Full name: Steve
   Email (for git): steve@example.ca
   Password (login + disk encryption): ********
   Again: ********
   Hostname [toonix]:

   1) /dev/sda  40G  VBOX HARDDISK
   Install to which disk? [1]:

   Erase /dev/sda and install Toonix? Type yes: yes
```

Then it wipes that disk, creates a LUKS2-encrypted btrfs root (unlocked at
boot with the same password), installs, sets your git `user.name` and
`user.email`, and reboots. No installer hub, no spokes, no clicking. It's
Fedora's text-mode installer underneath, driven by a kickstart that a small
`%pre` script writes from your answers. Packages come from the Fedora
mirrors, so the VM needs internet during the install.

### A. Toonix netinstall ISO (easiest)

Download `toonix-45-netinst-x86_64.iso` (about 1.3 GB) from
[Releases](../../releases), boot it in a new VM (settings above), answer the
questions.

It's Fedora's own netinstall image with the Toonix kickstart baked in by
`mkksiso`, so the boot menu and installer log screens still say Fedora.

### B. Official Fedora media plus a kickstart disc

1. Download the official **Fedora Everything netinstall** ISO from fedoraproject.org.
2. Download `toonix-45-oemdrv.iso` (under 1 MB) from Releases.
3. In VirtualBox, attach the netinstall ISO as the first optical drive and the
   OEMDRV ISO as a second one. Boot. Anaconda finds `ks.cfg` on the OEMDRV
   disc automatically and the same five questions appear.

On real hardware, boot the official netinstall media, press `e` at the boot
menu and append:

```
inst.ks=https://github.com/StevenWFry/toonix/releases/latest/download/toonix-install.ks
```

### C. Convert an existing Fedora install

On a Fedora 45 Xfce install:

```bash
git clone https://github.com/StevenWFry/toonix.git
cd toonix
sudo ./scripts/apply-local.sh
sudo reboot
```

It replaces `/etc/os-release` and the system-wide Xfce defaults. Package-owned
files it overwrites are kept as `*.pre-toonix`.

### Live ISO (optional, off by default)

Set `BUILD_LIVE="yes"` in `distro.conf` to also build a try-before-you-install
live ISO. Fedora 45's live installer only comes in a browser-based version,
so that image carries Firefox. The netinstall route doesn't.

---

## 4. Building

### On GitHub (recommended)

The workflow in `.github/workflows/build-iso.yml` runs on a GitHub runner:

1. Builds the kickstarts and the OEMDRV disc in a Fedora container.
2. Downloads the official Fedora netinstall ISO, checks it against Fedora's
   CHECKSUM file, and remasters it with `mkksiso`.
3. **Install test:** installs Toonix into a throwaway QEMU disk with the
   questions pre-answered, types the LUKS passphrase at boot, and checks from
   inside the installed system that the login screen is running, the root
   filesystem is encrypted and git is configured. Screenshots and the health
   report go to the `boot-test` branch.
4. Publishes a Release, but only if the install test passed. The ISO is also
   kept as the `iso` artifact for 30 days either way.

- **Run it manually:** Actions → *Build ISO* → *Run workflow*. Publishes a pre-release named `build-<n>`.
- **Cut a release:** `git tag v45.1 && git push origin v45.1`.

Expect 45 to 75 minutes per run, most of it the install test.

Repo setting needed once: Settings → Actions → General → Workflow
permissions → **Read and write permissions**, or the Release step is refused.

### Locally (any Fedora 45 machine or VM)

```bash
sudo dnf install lorax pykickstart xorriso mtools dosfstools isomd5sum python3-pillow
./scripts/build-ks.sh          # kickstarts           -> out/toonix-install.ks
./scripts/make-oemdrv.sh       # OEMDRV disc          -> out/toonix-45-oemdrv.iso
./scripts/build-netinst.sh     # remastered netinst   -> out/toonix-45-netinst-x86_64.iso
```

None of those need root. The optional live ISO (`sudo ./scripts/build-iso.sh`,
needs `lorax-lmc-novirt anaconda-tui`) runs anaconda against the host, so do
that one in a throwaway VM.

### Will it fit on GitHub?

Easily:

| Thing | Limit | Toonix |
|---|---|---|
| Single file in a git repo | 100 MiB hard limit | Biggest file is a ~160 KB wallpaper |
| Repo size | Recommended under 1 GB | Under 1 MB |
| Release asset | Each file under 2 GiB, no limit on total release size or bandwidth | Netinstall ISO about 1 GB |
| Actions minutes and artifact storage | Free on public repos | ~1 hour per build |

Release downloads on a **private** repo need you to be signed in, so
`inst.ks=https://…` and "download anywhere" only work while the repo is
public. Nothing secret lives in it.

---

## 5. Renaming

Edit [`distro.conf`](distro.conf):

```bash
DISTRO_NAME="Toonix"
DISTRO_ID="toonix"
DISTRO_CODENAME="Double-Double"
DISTRO_HOME_URL="https://github.com/StevenWFry/toonix"
RELEASEVER="45"
```

The build rewrites `Toonix`/`toonix` in file names and file contents of the
payload and kickstarts, and regenerates the artwork with the new wordmark.
Source files keep saying "toonix"; only the built output changes. If you
rename the GitHub repo, update `DISTRO_HOME_URL` and the URLs in this README.

---

## 6. Layout

```
distro.conf                 name, id, codename, Fedora release
kickstart/
  toonix-common.ks          locale, repos, package set (shared)
  toonix-install.ks         text-mode netinstall (asks for disk + user only)
  toonix-live.ks            optional live ISO
overlay/
  apply.sh                  branding + tuning; runs in kickstart %post or by hand
  files/                    files dropped onto / (firstboot service, doctor, configs)
scripts/
  build-ks.sh               flatten kickstarts, embed overlay as a payload
  build-netinst.sh          remaster Fedora's netinstall ISO with the kickstart (mkksiso)
  make-test-iso.sh          CI-only unattended variant for the install test
  build-iso.sh              optional live ISO (livemedia-creator)
  make-oemdrv.sh            OEMDRV kickstart disc
  apply-local.sh            convert an existing Fedora install
  stage-payload.sh          rename + assemble the payload
  ci-build.sh               what GitHub Actions runs
host/Check-ToonixHost.ps1   Windows host + VM checks (read-only by default)
tools/make-art.py           generates the wallpaper and logo (Pillow)
branding/                   generated art, committed for previews
```

---

## 7. Fine print

- **Trademarks.** Toonix is an unofficial remix. It is not Fedora and isn't endorsed by the Fedora Project. Fedora logos are removed (`generic-logos`) and the OS identifies as Toonix with `ID_LIKE=fedora`. See the [Fedora trademark guidelines](https://docs.fedoraproject.org/en-US/legal/trademark-guidelines/).
- **The leaf** is an original stylised drawing, not the leaf from the national flag. Wallpaper and logo are generated by `tools/make-art.py` and are MIT like everything else.
- **`ID=toonix`** is correct per the os-release spec but a few tools special-case `ID=fedora`. Toolbox is pre-configured (`/etc/containers/toolbox.conf`). If something else complains, that's the cause.
- **The installer says Fedora.** The netinstall ISO is Fedora's own boot image with a kickstart added; only the boot menu entries are renamed. The installed system is Toonix.

As for convincing the Government of Canada to drop Microsoft: step one is a
distro that boots. Step two is a procurement process measured in geological
time. We're on step one.
