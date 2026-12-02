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

An Ubuntu VM built with mkosi and run with QEMU/KVM. Each boot starts with a
fresh root overlay. `/data` is reused indefinitely.

On the Linux host, QEMU needs access to `/dev/kvm` and `/dev/dri/renderD128`, a
`tap-slop` interface that can reach the VM's gateway at `10.77.0.1`, a writable
`/var/cache/slop-homebrew`, and the game drive at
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
       sudo install -d -o root -g root -m 0700 "$mnt" "$mnt/ssh" "$mnt/gh" &&
       sudo install -o root -g root -m 0400 "$secrets/id_ed25519" "$mnt/ssh/id_ed25519" &&
       sudo install -o root -g root -m 0600 "$secrets/nas-credentials" "$mnt/nas-credentials"
   ```

   All files are relative to the image root and should be owned by root.

   | File              | Mode   | Description                                                                 |
   | ----------------- | ------ | --------------------------------------------------------------------------- |
   | `ssh/id_ed25519`  | `0400` | The VM's Ed25519 SSH host key. Doubles as Git's SSH and commit-signing key. |
   | `nas-credentials` | `0600` | The `username=` and `password=` lines for the read-only `/nas` mount.       |
   | `git-credentials` | `0600` | Git reads this file to authenticate over HTTPS.                             |
   | `gh/hosts.yml`    | `0600` | GitHub CLI reads its saved login from this file.                            |
   | `secrets.env`     | `0600` | API keys et al.                                                             |

   ```sh
   sudo umount "$mnt" && rmdir "$mnt"
   ```

3. `just build && just run`

   SSH listens on `10.77.0.2:22` and T3 on `10.77.0.2:3773`. In the guest, check
   the data mount with `findmnt /data` and the desktop with
   `cua-session cua-driver status`.

#### Booting on physical hardware

`slop.raw` is a full disk image (ESP plus a 100G root partition), so it can be
flashed to a real disk and booted via UEFI. Root is persistent between boots;
reflash to reset it. The data partition lives on the same disk, beyond the
image's partitions. On metal the network uses DHCP, and the 9p mounts (`/games`,
Homebrew cache) are skipped; they only exist in the VM.

Initial flash, on the host, with the target disk as `/dev/sdX` (wipes the whole
disk, which must be larger than the image). Root stays at the image's 100G; data
takes the rest of the disk.

```sh
just build
sudo dd if=mkosi.output/slop.raw of=/dev/sdX bs=64M status=progress
sudo partprobe /dev/sdX
sudo sgdisk -n 3:0:0 -c 3:slop-data /dev/sdX
sudo mkfs.xfs -L slop-data /dev/sdX3
```

`sgdisk` comes from `gdisk`. Populate the new data partition with the credential
files as in step 2 above, then boot the machine from the disk.

Upgrade to a new image without touching data: flash the image's partitions
individually, never the whole disk, since the image's partition table would
overwrite the data partition.

```sh
just build
loop=$(sudo losetup -Pf --show mkosi.output/slop.raw)
sudo dd if="${loop}p1" of=/dev/sdX1 bs=64M status=progress
sudo dd if="${loop}p2" of=/dev/sdX2 bs=64M status=progress
sudo losetup -d "$loop"
```

Flash ESP and root together: the boot entries reference the root filesystem's
UUID, which changes with every build.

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
- Open iTerm, go to the Preferences (⌘,): General → Preferences →
  `Load preferences from a custom folder or URL` →
  `/Users/your_name/src/pixelcmtd/dotfiles/cmmss`

#### Other software (esp. audio plugins)

A lot of software, especially audio plugins, isn't in Homebrew, or otherwise
easily automatable. This may be seen as a long to-do list.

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
- clone a big list of repos into `~/src`

### Updating

Using `topgrade` to update all installed packages is recommended. To keep
configurations in sync, `git pull && ./run base` (maybe `./run cmmss`,
`./run pikd`, etc) should usually do the trick. In some cases, manual patches
might be required after major changes.
