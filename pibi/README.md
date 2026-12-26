# Pibi

Based on `ghcr.io/ublue-os/bazzite:testing`, with DX development/ROCm tools,
Linux VMs and GPU passthrough, Ghostty, Helium and Podman. KDE desktop, without
Gaming Mode defaults.

Runtime power saving is disabled for GPUs (`amdgpu` `runpm=0`, `nvidia`
`NVreg_DynamicPowerManagement=0x00`), Wi-Fi (NetworkManager and driver-level
power save / ASPM), HDA audio, Bluetooth (`btusb`), and USB devices so desktop
peripherals stay responsive and survive KVM switches. This can increase idle
power use.

`pibi-nvidia` builds the same desktop image on
`ghcr.io/ublue-os/bazzite-nvidia:testing` with NVIDIA's legacy LTS driver for
Maxwell, Pascal (GTX 10xx), and Volta GPUs, omitting ROCm and swapping the
AMDGPU modprobe override for NVIDIA's.

## Switch from Bazzite

Install Bazzite, then from a checkout of this repository:

```sh
sudo bash pibi/trust.sh &&
  brh rebase ostree-image-signed:docker://ghcr.io/pixelcmtd/pibi:latest &&
  sudo systemctl reboot
```

On GTX 10xx or other legacy NVIDIA hardware, install Bazzite's NVIDIA image
first so its NVIDIA kernel arguments are in place, then rebase to
`ostree-image-signed:docker://ghcr.io/pixelcmtd/pibi-nvidia:latest` instead.

`pibi/trust.sh` installs `cosign.pub` and requires its signature for the rebase
and future updates. Once switched, normal Bazzite updates keep the image
current. VSCodium comes from `pikd/Brewfile`, its extensions from
`kilobase/Brewfile`.

After rebooting, install Pibi's system Flatpaks:

```sh
ujust install-flatpaks
```

This installs the gaming, OBS, and OS utility Flatpaks plus their runtimes from
`/etc/ublue-os/system_flatpaks`. Desktop apps come from `pikd`.

## VM setup

To configure virtualization and GPU passthrough on a machine:

```sh
ujust setup-virtualization virt-on
ujust setup-virtualization vfio-on
```

Follow the helper's device-binding instructions, then reboot.

## DaVinci Resolve

Resolve is not packaged for Fedora, so it runs in a dedicated distrobox
container, [davincibox](https://github.com/zelikos/davincibox), which ships
`setup-davinci` and the launcher. The `opencl` image targets AMD and Intel GPUs;
on `pibi-nvidia`, create the container with
`distrobox create -i ghcr.io/zelikos/davincibox:latest -n davincibox --nvidia`
instead. Download the current release from
[Blackmagic](https://www.blackmagicdesign.com/support/), then run:

```sh
distrobox create -i ghcr.io/zelikos/davincibox-opencl:latest -n davincibox
./DaVinci_Resolve_Studio_*_Linux.run --appimage-extract
distrobox enter davincibox -- setup-davinci squashfs-root/AppRun distrobox
rm -rf squashfs-root
distrobox enter davincibox -- sudo dnf update
```

For Studio, download the
[FFmpeg encoder ZIP](https://github.com/EdvinNilsson/ffmpeg_encoder_plugin/releases)
and the
[AAC import and export ZIP](https://github.com/hexitnz/resolve-linux-aac-full/releases).
Quit Resolve and run this from the directory containing both ZIPs:

```sh
distrobox enter davincibox
unzip ffmpeg_encoder_plugin.dvcp.bundle.zip &&
  unzip resolve-aac-21.2-adts.zip &&
  sudo mkdir -p /opt/resolve/IOPlugins &&
  sudo mv ffmpeg_encoder_plugin.dvcp.bundle /opt/resolve/IOPlugins/ &&
  cd aac-plugin-release-adts &&
  python3 install.py check --root /opt/resolve &&
  sudo python3 install.py install --root /opt/resolve
exit
```

## Flashable disk image

Build a raw disk image (or `qcow2` for a VM) with
[bootc-image-builder](https://github.com/osbuild/bootc-image-builder) using
[`pibi/disk.toml`](disk.toml):

```sh
mkdir -p pibi/output
sudo podman pull ghcr.io/pixelcmtd/pibi:latest
sudo podman run --rm --privileged --pull=newer \
  --security-opt label=type:unconfined_t \
  -v ./pibi/disk.toml:/config.toml:ro \
  -v ./pibi/output:/output \
  -v /var/lib/containers/storage:/var/lib/containers/storage \
  quay.io/centos-bootc/bootc-image-builder:latest \
  --type raw --rootfs btrfs --local --chown "$(id -u):$(id -g)" \
  ghcr.io/pixelcmtd/pibi:latest
```

Swap `--type raw` for `--type qcow2` for a VM image, or `pibi` for `pibi-nvidia`
on legacy NVIDIA hardware. Flash the raw image to an unmounted target disk:

```sh
sudo dd if=pibi/output/image/disk.raw of=/dev/sdX bs=64M status=progress conv=fsync
```

Once booted, normal `bootc` updates pull directly from GHCR, or enable
`bootc-fetch-apply-updates.timer` for automatic updates.

## Build

CI builds PRs and publishes signed `ghcr.io/pixelcmtd/pibi:latest` and
`ghcr.io/pixelcmtd/pibi-nvidia:latest` images daily and on relevant pushes to
`daddy`.

To build locally from the repository root:

```sh
podman build --pull --tag localhost/pibi:latest --file pibi/Containerfile .
```

For the legacy NVIDIA image:

```sh
podman build --pull \
  --build-arg BASE_IMAGE=ghcr.io/ublue-os/bazzite-nvidia:testing \
  --build-arg IMAGE_NAME=pibi-nvidia \
  --tag localhost/pibi-nvidia:latest \
  --file pibi/Containerfile .
```

## Sources

Adapted from
[Bazzite DX](https://github.com/ublue-os/bazzite-dx/tree/234a088181d9fdf7febcf9cdc8dc7d41e2969748)
and
[image-template](https://github.com/ublue-os/image-template/tree/d280996230fe87f6876d92acc352a0e0e288aaaf).
[Apache 2.0](LICENSE). DX configuration changes need to be copied manually.
