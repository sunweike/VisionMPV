#!/bin/sh
# Checks the two packed programs and unpacks them to where the Dockerfile takes them from.
#   build.sh <version> <folder with VisionMPV-Server-<version>-linux-*.tar.gz>
# The checksums are those in SHA256SUMS beside this file (SUMS=... names another list).
set -eu
version="$1"
from="$(cd "$2" && pwd)"
cd "$(dirname "$0")"
sums="$(cd "$(dirname "${SUMS:-SHA256SUMS}")" && pwd)/$(basename "${SUMS:-SHA256SUMS}")"
rm -rf dist
for arch in amd64 arm64; do
  name="VisionMPV-Server-$version-linux-$arch.tar.gz"
  line="$(grep -E "^[0-9a-f]{64}  $name\$" "$sums")" || {
    echo "SHA256SUMS has no line for $name" >&2
    exit 1
  }
  (cd "$from" && printf '%s\n' "$line" | sha256sum -c -)
  mkdir -p "dist/$arch"
  tar -xzf "$from/$name" -C "dist/$arch"
done
