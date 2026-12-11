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
manager (`dnfdragora` alone drags in the entire Qt6 stack). Firefox stays: it's
the default browser, and Fedora's installer UI runs inside one anyway. Want something back? Add it to `kickstart/toonix-common.ks` or
`EXTRA_RPMS` in `/etc/toonix/firstboot.conf`.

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

Three routes, pick one.

### A. Live ISO (easiest)

Download `toonix-45-x86_64.iso` from [Releases](../../releases), boot it in a
new VM (settings above), then **Install to Hard Drive**.

### B. Network install from official Fedora media (smallest download)

1. Download the official **Fedora Everything netinstall** ISO from fedoraproject.org.
2. Download `toonix-45-oemdrv.iso` from Releases.
3. In VirtualBox, attach the netinstall ISO as the first optical drive and the
   OEMDRV ISO as a second optical drive. Boot.
4. Anaconda finds `ks.cfg` on the OEMDRV disc automatically. It stops only to
   ask for the **disk** and the **user account**, on purpose, so nothing gets
   wiped without a click.

On real hardware, boot the netinstall media, press `e` at the boot menu and
append:

```
inst.ks=https://github.com/StevenWFry/toonix/releases/latest/download/toonix-install.ks
```

### C. Convert an existing Fedora install

On a Fedora 45 Xfce install (any spin works, but you'll get Xfce added):

```bash
git clone https://github.com/StevenWFry/toonix.git
cd toonix
sudo ./scripts/apply-local.sh
sudo reboot
```

It replaces `/etc/os-release` and the system-wide Xfce defaults. Package-owned
files it overwrites are kept as `*.pre-toonix`.

---

## 4. Building

### On GitHub (recommended)

The workflow in `.github/workflows/build-iso.yml` builds in a privileged
Fedora container on a GitHub runner and publishes a Release.

- **Run it manually:** Actions → *Build ISO* → *Run workflow*. Publishes a pre-release named `build-<n>`.
- **Cut a release:** `git tag v45.1 && git push origin v45.1`.

Expect 30 to 60 minutes per build. Every run also boots the ISO in QEMU and
saves screenshots at 60, 150 and 240 seconds as the `boot-test` artifact, so
you can see whether it reached the desktop without downloading 2 GB.

### Locally (Fedora 45 host or VM, as root)

```bash
sudo dnf install lorax lorax-lmc-novirt anaconda-tui pykickstart xorriso python3-pillow
sudo ./scripts/build-iso.sh       # live ISO      -> out/toonix-45-x86_64.iso
./scripts/make-oemdrv.sh          # OEMDRV disc   -> out/toonix-45-oemdrv.iso
./scripts/build-ks.sh             # kickstarts only (fast; validates with ksvalidator)
```

`livemedia-creator --no-virt` runs anaconda against the host. Do it in a
throwaway VM, not on anything you love. A Fedora VM inside VirtualBox works
fine for this; no nested virtualization needed.

### Will it fit on GitHub?

Yes, as long as the ISO stays out of git:

| Thing | Limit | Toonix |
|---|---|---|
| Single file in a git repo | 100 MiB hard limit | Biggest file is a ~160 KB wallpaper |
| Repo size | Recommended under 1 GB | Under 1 MB |
| Release asset | Each file under 2 GiB, no limit on total release size or bandwidth | Live ISO should land around 1.8 to 2 GB; `build-iso.sh` fails loudly if it hits 2 GiB |
| Actions artifact storage | Counts against your quota | Not used for ISOs, only for failure logs |
| Actions minutes | Unlimited on public repos; 2,000/month free on private | ~45 min per build |

One catch: Release downloads on a **private** repo need you to be signed in,
so `inst.ks=https://…` and "download anywhere" only work if the repo is
public. Nothing secret lives in it (no passwords, no keys).

If the ISO ever creeps past 2 GiB: trim packages, or fall back to route B,
which never needs more than a few hundred KB from GitHub.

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
  toonix-live.ks            live ISO specifics
  toonix-install.ks         netinstall specifics (asks for disk + user only)
overlay/
  apply.sh                  branding + tuning; runs in kickstart %post or by hand
  files/                    files dropped onto / (firstboot service, doctor, configs)
scripts/
  build-ks.sh               flatten kickstarts, embed overlay as a payload
  build-iso.sh              livemedia-creator wrapper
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
- **Untested until the first CI run:** this repo was written without access to Fedora mirrors, so the first `Build ISO` run is the real test. The parts most likely to need a tweak are the `fedora-release` → `generic-release` swap (best effort, allowed to fail) and SELinux labelling when building on GitHub's Ubuntu runners (handled with `setfiles -c`; if labels are wrong the live session will complain at login).

As for convincing the Government of Canada to drop Microsoft: step one is a
distro that boots. Step two is a procurement process measured in geological
time. We're on step one.
