#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds the image twice, in two separate copies of this repository, and compares the results.
# Identical SHA-256 hashes mean the build is reproducible: anyone building the same commit gets
# the same bytes. If they differ, scripts/compare-isos.sh reports where.
#
# Both builds fetch packages from the Debian mirror, so they must run close together: a package
# updated on the mirror between the two builds is a real difference, not a build problem.
#
# Usage (as root): [VARIANT=desktop] scripts/reproducibility-check.sh [work-dir]
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
work=${1:-$(mktemp -d)}
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(git -C "$here" log -1 --format=%ct)}"
# The image variant to check (variants/), passed on to make.
export VARIANT="${VARIANT:-minimal}"
echo "Variant: $VARIANT"

for n in 1 2; do
    rm -rf "$work/build$n"
    mkdir -p "$work/build$n"
    # Copy the repository without earlier build output.
    git -C "$here" archive HEAD | tar -x -C "$work/build$n"
    echo "=== Build $n ==="
    (cd "$work/build$n" && make build SOURCE_DATE_EPOCH="$SOURCE_DATE_EPOCH" >/dev/null 2>&1) \
      || { echo "error: build $n failed; see $work/build$n/build.log" >&2; exit 2; }
done

iso1=$(ls "$work"/build1/*.hybrid.iso)
iso2=$(ls "$work"/build2/*.hybrid.iso)
# Exits 0 if identical, 1 with a report of where they differ.
sh "$here/scripts/compare-isos.sh" "$iso1" "$iso2" "$work"
