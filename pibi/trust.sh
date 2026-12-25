#!/bin/bash
set -euo pipefail

if [[ $EUID -ne 0 || $# -gt 1 ]]; then
    echo "Usage: sudo $0 [cosign.pub]" >&2
    exit 1
fi

key_source=${1:-$(dirname -- "$0")/../cosign.pub}
if ! grep -qx -- '-----BEGIN PUBLIC KEY-----' "$key_source"; then
    echo "Expected a PEM public key" >&2
    exit 1
fi
openssl pkey -pubin -in "$key_source" -noout

images=(
    ghcr.io/pixelcmtd/pibi
    ghcr.io/pixelcmtd/pibi-nvidia
)
key_path=/etc/pki/containers/pibi.pub
policy=/etc/containers/policy.json
pending=$(mktemp /etc/containers/.pibi-policy.XXXXXX)
trap 'rm -f "$pending"' EXIT

images_json=$(printf '%s\n' "${images[@]}" | jq -R . | jq -s .)
jq --argjson images "$images_json" --arg key "$key_path" '
    if (.default | type) != "array" then error("Invalid container policy") else . end
    | .transports.docker |= ((. // {}) | with_entries(
        .key as $k
        | select(($images | any(. as $img | $k == $img or ($k | startswith($img + ":")) or ($k | startswith($img + "@")))) | not)
    ))
    | reduce $images[] as $image (.;
        .transports.docker[$image] = [{
            type: "sigstoreSigned",
            keyPath: $key,
            signedIdentity: {type: "matchRepository"}
        }]
    )
' "$policy" > "$pending"

install -d -m 0755 /etc/pki/containers
openssl pkey -pubin -in "$key_source" -pubout -out "$key_path"
chmod 0644 "$key_path"
install -d -m 0755 /etc/containers/registries.d
{
    echo "docker:"
    for image in "${images[@]}"; do
        printf '  %s:\n    use-sigstore-attachments: true\n' "$image"
    done
} > /etc/containers/registries.d/pibi.yaml
chmod 0644 /etc/containers/registries.d/pibi.yaml

chmod 0644 "$pending"
mv -f "$pending" "$policy"
trap - EXIT
