# Pibi

Based on `ghcr.io/ublue-os/bazzite:testing`, with DX development/ROCm tools,
Linux VMs and GPU passthrough, Ghostty, Helium and Podman. KDE desktop, without
Gaming Mode defaults.

AMDGPU uses `runpm=0` to keep the GPU awake when the KVM switches away. This can
increase idle power use.

`pibi-nvidia` builds the same desktop image on
`ghcr.io/ublue-os/bazzite-nvidia:testing` with NVIDIA's legacy LTS driver for
Maxwell, Pascal (GTX 10xx), and Volta GPUs, omitting ROCm and the AMDGPU
modprobe override.

## Build and publish

From the repository root:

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

CI builds PRs and publishes `ghcr.io/pixelcmtd/pibi:latest` and
`ghcr.io/pixelcmtd/pibi-nvidia:latest` daily and on relevant pushes to `daddy`.
One-time signing setup:

```sh
cosign generate-key-pair
gh secret set SIGNING_SECRET < cosign.key
gh secret set COSIGN_PASSWORD
```

Commit `cosign.pub`, keep `cosign.key` private, and make the GHCR packages
public. Builds require the public key. `cosign` is in the base Brewfile.

## Switch

After the first publication:

```sh
sudo bash ./trust.sh cosign.pub &&
  sudo rpm-ostree uninstall ghostty helium-bin &&
  brh rebase ostree-image-signed:docker://ghcr.io/pixelcmtd/pibi:latest &&
  sudo systemctl reboot
```

On GTX 10xx or other legacy NVIDIA hardware, install Bazzite's NVIDIA image
first so its NVIDIA kernel arguments are in place, then rebase to
`ostree-image-signed:docker://ghcr.io/pixelcmtd/pibi-nvidia:latest`.

Run this on the PC where you generated the key. It trusts that local public key
for Pibi and `pibi-nvidia` and requires its signature for the rebase and
updates. One reboot. VSCodium comes from `pikd/Brewfile`, its extensions from
`kilobase/Brewfile`.

After rebooting, install the Flatpak defaults:

```sh
ujust install-flatpaks
```

## Sayso

`ujust install-flatpaks` includes Sayso. Run `ujust install-sayso` to install it
separately. Launch Sayso, download a speech model, and use Ctrl+Alt+Space.
Version 0.14.1 is pinned; `flatpak update` cannot update its upstream bundle.

## Sidra

`ujust install-flatpaks` includes Sidra. Run `ujust install-sidra` to install it
separately, then launch Sidra and sign in to Apple Music. Version 1.2.1 is
pinned; `flatpak update` cannot update its upstream bundle.

## Java Web Start

Run `javaws path/to/file.jnlp`. Fedora provides IcedTea-Web; Adoptium's RPM
repository provides Temurin 8 and the Java 21 dependency. The launcher selects
Java 8 without changing the default Java. Image builds install current package
versions.

## VM setup

If the machine still needs virtualization and GPU passthrough configured:

```sh
ujust setup-virtualization virt-on
ujust setup-virtualization vfio-on
```

Follow the helper's device-binding instructions, then reboot. Existing VM
configuration carries over when rebasing.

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

## Sources

Adapted from
[Bazzite DX](https://github.com/ublue-os/bazzite-dx/tree/234a088181d9fdf7febcf9cdc8dc7d41e2969748)
and
[image-template](https://github.com/ublue-os/image-template/tree/d280996230fe87f6876d92acc352a0e0e288aaaf).
[Apache 2.0](LICENSE). DX configuration changes need to be copied manually.
