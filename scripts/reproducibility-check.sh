#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds the image twice, in two separate copies of this repository, and compares the results.
# Identical SHA-256 hashes mean the build is reproducible: anyone building the same commit gets
# the same bytes. If they differ, the report lists which files inside the ISOs differ.
#
# Both builds fetch packages from the Debian mirror, so they must run close together: a package
# updated on the mirror between the two builds is a real difference, not a build problem.
#
# Usage (as root): scripts/reproducibility-check.sh [work-dir]
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
work=${1:-$(mktemp -d)}
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(git -C "$here" log -1 --format=%ct)}"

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
h1=$(sha256sum "$iso1" | cut -d' ' -f1)
h2=$(sha256sum "$iso2" | cut -d' ' -f1)
echo "build 1: $h1"
echo "build 2: $h2"

if [ "$h1" = "$h2" ]; then
    echo "REPRODUCIBLE: both builds produced identical ISOs."
    exit 0
fi

echo "NOT REPRODUCIBLE: the ISOs differ."
for n in 1 2; do
    mkdir -p "$work/tree$n"
    xorriso -osirrox on -indev "$work/build$n"/*.hybrid.iso -extract / "$work/tree$n" >/dev/null 2>&1 || true
done
echo "Files that differ inside the ISOs:"
(cd "$work/tree1" && find . -type f | sort) > "$work/list"
while read -r f; do
    cmp -s "$work/tree1/$f" "$work/tree2/$f" || echo "  $f"
done < "$work/list"
if command -v diffoscope >/dev/null 2>&1; then
    echo "Running diffoscope (report in $work/diffoscope.txt)..."
    diffoscope --text "$work/diffoscope.txt" "$iso1" "$iso2" >/dev/null 2>&1 || true
fi
exit 1
