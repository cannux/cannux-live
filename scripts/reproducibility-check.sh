#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds the image twice, in two separate copies of this repository, and compares the results.
# Identical SHA-256 hashes mean the build is reproducible: anyone building the same commit gets
# the same bytes. If they differ, the report lists which files inside the ISOs differ.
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

# Most differences are inside the compressed root filesystem, so unpack it and compare
# file by file: contents, then permissions, owners, timestamps and symlink targets.
sq1="$work/tree1/live/filesystem.squashfs"
sq2="$work/tree2/live/filesystem.squashfs"
if [ -f "$sq1" ] && [ -f "$sq2" ] && ! cmp -s "$sq1" "$sq2"; then
    for n in 1 2; do
        rm -rf "$work/root$n"
        unsquashfs -no-progress -quiet -d "$work/root$n" "$work/tree$n/live/filesystem.squashfs" >/dev/null 2>&1 || true
        # Listing with numeric owners and full timestamps, without the leading root path.
        unsquashfs -lln -d '' "$work/tree$n/live/filesystem.squashfs" 2>/dev/null | sort -k6 > "$work/meta$n"
        (cd "$work/root$n" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$work/sums$n"
    done
    echo
    echo "Files with different contents inside filesystem.squashfs:"
    diff "$work/sums1" "$work/sums2" | sed -n 's/^< [0-9a-f]*  \./  /p' | tee "$work/changed"
    echo
    echo "Files only in one build:"
    cut -c67- "$work/sums1" > "$work/names1"
    cut -c67- "$work/sums2" > "$work/names2"
    diff "$work/names1" "$work/names2" | grep '^[<>]' || echo "  (none)"
    echo
    echo "Metadata differences (permissions, owner, size, time, name), first 40:"
    diff "$work/meta1" "$work/meta2" | grep '^[<>]' | head -n 40 || echo "  (none)"
    if command -v diffoscope >/dev/null 2>&1 && [ -s "$work/changed" ]; then
        echo
        echo "Running diffoscope on each changed file (report in $work/diffoscope.txt)..."
        : > "$work/diffoscope.txt"
        while read -r f; do
            diffoscope --text - "$work/root1$f" "$work/root2$f" >> "$work/diffoscope.txt" 2>&1 || true
        done < "$work/changed"
    fi
fi
exit 1
