# vim: set ft=make :

# Adapted for Pibi from Bazzite DX, 2026-10-26.
# Configure virtualization and serial permissions.
[group('system')]
dx-group:
    #!/usr/bin/pkexec bash
    append_group() {
        local group_name="$1"
        if ! grep -q "^$group_name:" /etc/group; then
            echo "Appending $group_name to /etc/group"
            grep "^$group_name:" /usr/lib/group | sudo tee -a /etc/group > /dev/null
        fi
    }

    GROUPS_ADD=("libvirt" "dialout")

    for GROUP_ADD in "${GROUPS_ADD[@]}" ; do
        append_group $GROUP_ADD
        usermod -aG $GROUP_ADD {{ `id -un` }}
    done

    echo "Reboot system and log back in to use libvirt and serial connections."

# Install or update Pibi's system Flatpaks.
[group('apps')]
install-flatpaks:
    #!/usr/bin/bash
    set -euo pipefail
    flatpak remote-add --system --if-not-exists flathub /etc/flatpak/remotes.d/flathub.flatpakrepo
    flatpak remote-modify --system --enable flathub
    xargs --no-run-if-empty --arg-file=/etc/ublue-os/system_flatpaks \
        flatpak install --system --assumeyes --noninteractive --or-update flathub
    flatpak remote-add --system --if-not-exists wimpysworld https://flatpak.wimpys.world/wimpysworld.flatpakrepo
    flatpak install --system --assumeyes --noninteractive --or-update wimpysworld world.wimpys.sidra
    ujust install-sayso

# Install or update Sayso's upstream Flatpak bundle.
[group('apps')]
install-sayso:
    #!/usr/bin/bash
    set -euo pipefail
    tag=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/watzon/sayso/releases/latest)
    tag=${tag##*/}
    bundle=$(mktemp --suffix=.flatpak)
    trap 'rm -- "$bundle"' EXIT
    curl -fL -o "$bundle" "https://github.com/watzon/sayso/releases/download/${tag}/sayso-${tag#v}-linux-x86_64.flatpak"
    flatpak install --system -y --noninteractive --or-update "$bundle"
