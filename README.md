# dotfiles

A bunch of `dotfiles` and scripts for installing them with GNU Stow, as well as
installing all the actual packages.

<!-- toc GFM -->

- [Images](#images)
  - [**Pi**xie's **B**azzite **I**mage (`pibi`)](#pixies-bazzite-image-pibi)
- [Configs](#configs)
  - [**Pi**xie's **K**DE **D**esktop (`pikd`)](#pixies-kde-desktop-pikd)
  - [**c**hrissx **M**edia **m**acOS **S**etup **S**cripts (`cmmss`)](#chrissx-media-macos-setup-scripts-cmmss)
    - [Other software (esp. audio plugins)](#other-software-esp-audio-plugins)
  - [`base`](#base)
  - [`kilobase`](#kilobase)
  - [Updating](#updating)

<!-- toc -->

## Images

### **Pi**xie's **B**azzite **I**mage (`pibi`)

[A Fedora Atomic image similar to Bazzite DX](pibi/README.md).

### `slop`

An Ubuntu image built with mkosi for QEMU/KVM and physical machines. On every
boot the initrd recursively deletes `@runtime`, including nested subvolumes, and
creates a writable Btrfs snapshot of the read-only `@root-<version>`. Root
writes, including Docker storage, use disk space and disappear on reboot. The
XFS filesystem at `/data` persists.

On the Linux host, QEMU needs access to `/dev/kvm` and `/dev/dri/renderD128`,
either a `tap-slop` interface that can reach the VM's gateway at `10.77.0.1` or
a Linux bridge passed via `SLOP_BRIDGE` (allowed in `/etc/qemu/bridge.conf`), a
writable `/var/cache/slop-homebrew`, and the game drive at
`/run/media/system/Games_Linux_25`.

1. In the `slop/` directory, create the data image once with `xfsprogs`
   installed on the host. Format the raw file itself as XFS with the label
   `slop-data`.

   ```sh
   export SLOP_DATA=/home/pixel/slop-data.raw
   test ! -e "$SLOP_DATA" &&
       (umask 077; truncate -s 100G "$SLOP_DATA") &&
       mkfs.xfs -L slop-data "$SLOP_DATA"
   ```

2. Loop-mount the new image on the host and populate it as root. Point `secrets`
   at the directory where you've prepared the credential files.

   ```sh
   secrets=/absolute/path/to/credentials
   mnt=$(mktemp -d) &&
       sudo mount -o loop "$SLOP_DATA" "$mnt" &&
       sudo install -d -o root -g root -m 0700 "$mnt" "$mnt/ssh" &&
       sudo install -o root -g root -m 0400 "$secrets/id_ed25519" "$mnt/ssh/id_ed25519" &&
       sudo install -o root -g root -m 0600 "$secrets/nas-credentials" "$mnt/nas-credentials"
   ```

   All files are relative to the image root and should be owned by root.

   | File              | Mode   | Description                                                                          |
   | ----------------- | ------ | ------------------------------------------------------------------------------------ |
   | `ssh/id_ed25519`  | `0400` | The VM's Ed25519 SSH host key. Doubles as Git's SSH and commit-signing key.          |
   | `nas-credentials` | `0600` | The `username=` and `password=` lines for the read-only `/nas` mount.                |
   | `secrets.env`     | `0600` | API keys et al.                                                                      |
   | `machine-id`      | `0444` | Persistent systemd machine ID. Auto-generated in the initrd on first boot if absent. |
   | `hostname`        | `0644` | Optional static hostname. When absent, systemd uses DHCP or `slop-????`.             |
   | `vnc-password`    | `0600` | Optional VNC password (up to 8 chars). Auto-generated on first boot if absent.       |

   ```sh
   sudo umount "$mnt" && rmdir "$mnt"
   ```

3. `just pull && just run` (or `just build && just run` to build locally, and
   `SLOP_BRIDGE=br0 just run` for DHCP over a host bridge)

   `just pull` verifies the signed `ghcr.io/pixelcmtd/slop:latest` OCI artifact
   with `cosign`, downloads it with `oras`, and sparsely decompresses
   `slop.raw.zst` into `mkosi.output/`.

   `just run` boots the split kernel and initrd directly. Keep them together
   with the matching disk image. Both boot paths select the root using the
   initrd's `IMAGE_VERSION`.

   In TAP mode, SSH listens on `10.77.0.2:22` and T3 on `10.77.0.2:3773`. In
   bridge mode, the VM derives a stable MAC from `machine-id` and requests an IP
   via DHCP. Persistent systemd journals are bind-mounted from `/data/journal`
   onto `/var/log/journal`, and `/root` is bind-mounted from `/data/home`
   (existing `/data` layouts are migrated automatically on first boot). On every
   boot, `systemd-tmpfiles` and `slop-home.service` reconcile persistent
   directories, agent `AGENTS.md`/`skills` symlinks (Codex, Pi, Antigravity),
   default `/root/.t3/userdata/settings.json` if absent, and sync `base` and
   `janina` into `/root`.

4. On a fresh `/data` partition (or once after upgrading from the old
   `t3.service`), run `slop-setup-data` inside the guest:

   ```sh
   slop-setup-data
   ```

   This installs Homebrew, runs `./run base janina slop` (which installs the
   Brewfiles, agent CLIs, and T3 Code via `t3.codes/install.sh` and
   `t3 up --lan --yes` as a systemd user service with slop's drop-in in
   `/etc/systemd/user/t3code.service.d/10-slop.conf`), logs in to GitHub via
   `gh auth login` (populating `/data/gh/hosts.yml` and `/data/git-credentials`),
   clones `CMJanina/.agents` to `/root/src/github.com/CMJanina/.agents`,
   registers the `desktop` MCP server across Codex, Antigravity, and Pi, sets up
   `/data/pip-global` with `PyYAML` and `pymupdf`, links `config/rules` into any
   existing T3 Antigravity provider profile, and warns about any missing
   credential files. Agent OAuth/CLI logins (Codex, Antigravity, Pi, OpenCode)
   still have to be completed once per `/data` partition. After Antigravity's
   first run in T3 creates its provider profile
   directory, re-run `slop-setup-data` once so its `config/rules` symlink is
   created.

   To install the same T3 Code server and agent toolchain on another Linux box
   (e.g. stock `pibi`), run `./run base janina slop` (or `./run slop`).

   Verify the data mounts with `findmnt /data && findmnt /root`, T3 with
   `systemctl --user status t3code`, and the agent desktop daemon with
   `systemctl --user status t3os-spaced` (connect a VNC viewer to port `5999`
   using the password in `/data/vnc-password` to watch the main screen and any
   live agent spaces).

#### Booting on physical hardware

`slop.raw` is a minimized GPT disk image with a 512 MiB EFI system partition
(`p1`) and a zstd-compressed Btrfs root partition (`p2`). On boot,
`systemd-repart` and `systemd-growfs-root.service` grow `p2` and its filesystem
into any free space before the next partition. In the VM, `just run` resizes the
qcow2 overlay to 64 GiB before booting. Boot on physical hardware in UEFI mode
with Secure Boot disabled. The unified kernel image (UKI) exposes the same
version as `slop.version=` on the kernel command line. Physical machines use
DHCP. The 9p mount (`/games`) only runs in the VM.

With a separate XFS disk labeled `slop-data`, flash `slop.raw` to the OS disk
only. To put `/data` on the same disk instead, use the following initial flash
procedure. Replace `/dev/sdX` with an unmounted target disk larger than 64 GiB
plus space for the ESP and data. This erases the existing partition layout,
grows root (`p2`) to 64 GiB and gives the rest of the disk to data. On first
boot, the Btrfs filesystem expands to fill `p2`.

```sh
just pull &&
    sudo dd if=mkosi.output/slop.raw of=/dev/sdX bs=64M status=progress &&
    sudo sgdisk -e /dev/sdX &&
    echo ",64G" | sudo sfdisk -N 2 --no-reread /dev/sdX &&
    sudo sgdisk -n 3:0:0 -c 3:slop-data /dev/sdX &&
    sudo partprobe /dev/sdX &&
    sudo mkfs.xfs -L slop-data /dev/sdX3
```

`sgdisk` comes from `gdisk` and `sfdisk` from `util-linux`. `-e` moves the
backup GPT to the end of the target disk, `sfdisk -N 2` expands `p2` in place to
64 GiB, and `-n 3:0:0` gives the remaining space to `slop-data`. Populate the
new data partition with the credential files as in step 2 above, boot the
machine from the disk, and run `slop-setup-data` once.

#### Updating physical hardware

On physical machines, `slop-update.timer` checks `ghcr.io/pixelcmtd/slop:os`
about every six hours. Run these commands to check now and inspect boot entries.

```sh
systemctl start slop-update.service
bootctl list
```

Podman verifies the image against `cosign.pub` and caches layers in `@images`
outside the disposable root. `systemd-sysupdate` snapshots the image as a
read-only `@root-<version>` and installs its matching UKI. Reboot when ready. If
the new entry fails to reach `boot-complete.target` three times, systemd-boot
selects the previous version on the next boot. VMs still use `just pull` on the
host.

For a one-time upgrade from an image without `slop-update`, boot another OS,
unmount the disk and flash the ESP and root partitions individually. A
whole-disk flash would overwrite the partition table and lose the data
partition. On the next boot, `systemd-growfs-root.service` expands the newly
flashed root filesystem back to fill `/dev/sdX2`.

```sh
(
    set -e
    just pull
    loop=$(sudo losetup -Pf --show mkosi.output/slop.raw)
    trap 'sudo losetup -d "$loop"' EXIT
    sudo dd if="${loop}p1" of=/dev/sdX1 bs=64M status=progress
    sudo dd if="${loop}p2" of=/dev/sdX2 bs=64M status=progress
)
```

Flash ESP and root together so the kernel and initrd on the ESP match the kernel
modules on the root filesystem.

## Configs

### **Pi**xie's **K**DE **D**esktop (`pikd`)

Installs desktop apps and configures KDE Plasma, mainly `pibi`:

```sh
curl -L https://github.com/pixelcmtd/dotfiles/raw/daddy/install | sh -s pikd
```

### **c**hrissx **M**edia **m**acOS **S**etup **S**cripts (`cmmss`)

A set of scripts for easily installing a lot of packages and configuration,
primarily on "Apple silicon" (ARM), currently macOS 15 Sequoia and macOS 27
Golden Gate.

> [!WARNING]
> Older macOS versions, as well as Intel-based versions are unsupported. Expect
> to run into issues, patching them should be pretty easy though.

> [!NOTE]
> I am currently testing CMMSS on macOS 27.

- Grant Terminal Full Disk Access (in the System Settings)
- Install [XCode](https://apps.apple.com/de/app/xcode/id497799835) from the App
  Store (`open -a "App Store" https://apps.apple.com/de/app/xcode/id497799835`)
  or [Apple Developer page](https://developer.apple.com/download/all/?q=Xcode)
- Run `sudo xcodebuild -license` and agree to the license
- Run
  `curl -L https://github.com/pixelcmtd/dotfiles/raw/daddy/install | sh -s cmmss`
- Add `~/.local/bin/discretescroll` in System Settings → Privacy & Security →
  Accessibility, then sign out and back in. If the DiscreteScroll app is in
  Login Items, remove it to avoid running two scroll filters.
- Open iTerm, go to the Preferences (⌘,): General → Preferences →
  `Load preferences from a custom folder or URL` →
  `/Users/your_name/src/github.com/pixelcmtd/dotfiles/cmmss`

#### Other software (esp. audio plugins)

A lot of software, especially audio plugins, isn't in Homebrew, or otherwise
easily automatable. This may be seen as a long to-do list.

- [Affinity V2 purchases](https://store.serif.com/)
- [EasyEDA](https://easyeda.com/page/download)
- [Mumble](https://www.mumble.info/downloads/)
- [TinkerTool](https://www.bresink.com/osx/0TinkerTool/download.php)
- [XLN](https://www.xlnaudio.com/install)
- [destroyfx](http://destroyfx.org)
- [Ample](https://www.amplesound.net/en/download.asp)
- [Plugin Alliance](https://www.plugin-alliance.com/en/installation-manager.html#downloads)
- Antares (installed through my Homebrew)
- Native Access (installed through Homebrew)
- Softube Central (installed through Homebrew)
- [GVST](https://www.gvst.co.uk/downloads.htm)
- [Melodyne](https://services.celemony.com/cgi-bin/WebObjects/LicenseApp.woa/wa/LoginDA)

### `base`

> [!NOTE]
> `base` is not intended for individual install, but for installation through
> one of the config systems listed above.

Finishes up the install, specifically the following steps:

- disable brew analytics
- install [many homebrew formulae, and cargo and go packages](base/Brewfile)
- disable dart analytics
- install flutter stable from `fvm`

### `kilobase`

The part of `base` that you wouldn't want for a minimal/devcontainer/… install:

- install [a few more packages](kilobase/Brewfile)
- clone GitHub repos into `~/src/github.com/<owner>/<repo>`

Manual browser setup: install Violentmonkey and add the following userscript on
all machines manually:

```js
// ==UserScript==
// @name         Replace YouTube Premium Logo with GockTube
// @namespace    http://tampermonkey.net/
// @version      1.0
// @description  Replaces the "Premium" header logo with "GockTube" and hides the country code
// @match        https://www.youtube.com/*
// @run-at       document-idle
// @grant        none
// ==/UserScript==

(function () {
    'use strict';

    function replaceLogo() {
        document.querySelectorAll('ytd-topbar-logo-renderer').forEach((renderer) => {
            const country = renderer.querySelector('#country-code');
            if (country) country.style.display = 'none';

            const icon = renderer.querySelector('#logo-icon');
            const wordmark = icon?.querySelector('svg g[id^="youtube-paths"]');
            if (!wordmark) return;

            const svg = wordmark.closest('svg');
            const text = document.createElementNS('http://www.w3.org/2000/svg', 'text');
            text.textContent = 'GockTube';
            text.setAttribute('x', '32');
            text.setAttribute('y', '16.5');
            Object.assign(text.style, {
                fontFamily: "'YouTube Sans', 'Roboto Condensed', sans-serif",
                fontSize: '18.5px',
                fontWeight: '700',
                letterSpacing: '-0.6px',
            });

            wordmark.replaceWith(text);
            const width = Math.ceil(32 + (text.getComputedTextLength() || 82)) + 2;
            svg.setAttribute('viewBox', `0 0 ${width} 20`);
            svg.setAttribute('width', String(width));
            svg.style.width = `${width}px`;
            icon.style.width = 'auto';
        });
    }

    replaceLogo();
    new MutationObserver(replaceLogo).observe(document.documentElement, {
        childList: true,
        subtree: true,
    });
})();
```

### Updating

Using `topgrade` to update all installed packages is recommended. To keep
configurations in sync, `git pull && ./run base` (maybe `./run cmmss`,
`./run pikd`, etc) should usually do the trick. In some cases, manual patches
might be required after major changes.
