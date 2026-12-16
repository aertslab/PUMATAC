#!/usr/bin/env bash
# Import the authors' archived Singularity image for local Docker runs.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
image=${1:-$tmp/toolkit.img}
if [[ $# == 0 ]]; then
    curl -fL https://resources.aertslab.org/papers/PUMATAC/PUMATAC_dependencies/cache/vibsinglecellnf-singlecelltoolkit-2024-04-09-62429e9.img -o "$image"
fi
echo "b715a30cb76b6fc74349d2cf3288b78bce21efcbf86e2c9b8f17ac851a757a6c  $image" | sha256sum -c -

# This pinned image has a 40 KiB SIF header before the SquashFS filesystem.
unsquashfs -no-progress -no-xattrs -offset 40960 -d "$tmp/root" "$image"
tar -C "$tmp/root" -cf - . | docker import \
    --change 'ENV PATH=/opt/venv/bin:/usr/local/bin:/usr/bin:/bin' \
    - localhost/pumatac/singlecelltoolkit:2024-04-09-62429e9
