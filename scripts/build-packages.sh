#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds the Cannux packages listed in packages/sources from their pinned commits and puts the
# .deb files in config/packages.chroot/, which live-build installs into the image.
#
# Usage: scripts/build-packages.sh [OUTPUT_DIR]   (default config/packages.chroot)
# Needs root (to install build dependencies), git, dpkg-dev and network access.
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-$here/config/packages.chroot}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$out"
rm -f "$out"/*.deb

grep -v '^[[:space:]]*\(#\|$\)' "$here/packages/sources" | while read -r name repo commit; do
    case "$commit" in
        *[!0-9a-f]*|"") echo "error: $name: '$commit' is not a full commit ID" >&2; exit 1 ;;
    esac
    [ "${#commit}" -eq 40 ] || { echo "error: $name: commit must be the full 40-character ID" >&2; exit 1; }

    echo "== $name: $repo at $commit"
    src="$work/$name"
    git init -q "$src"
    git -C "$src" fetch -q --depth 1 "$repo" "$commit"
    git -C "$src" checkout -q --detach FETCH_HEAD
    got=$(git -C "$src" rev-parse HEAD)
    [ "$got" = "$commit" ] || { echo "error: $name: fetched $got, expected $commit" >&2; exit 1; }

    apt-get build-dep -y -qq "$src" >/dev/null
    # The package's own commit time, so the same commit always builds the same .deb.
    SOURCE_DATE_EPOCH=$(git -C "$src" log -1 --format=%ct)
    export SOURCE_DATE_EPOCH
    (cd "$src" && dpkg-buildpackage -us -uc -b) > "$work/$name.log" 2>&1 || {
        tail -n 50 "$work/$name.log" >&2
        echo "error: $name: build failed" >&2
        exit 1
    }
    for deb in "$work"/*.deb; do
        [ -e "$deb" ] || { echo "error: $name: no .deb produced" >&2; exit 1; }
        dpkg-deb --field "$deb" Package Version Architecture | tr '\n' ' '
        echo
        mv "$deb" "$out/"
    done
done
ls -l "$out"
