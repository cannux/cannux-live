#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Compares two Cannux ISOs and, if they differ, reports where: the bytes of the whole ISO, the
# files on it, the dates and details of its entries, then file by file inside the compressed
# system (contents, permissions, owners, dates). Used by the reproducibility checks, and handy
# for comparing a CI build with a local one.
#
# It writes into the work folder: changed (files with different contents inside the system),
# meta1 and meta2 (the system's listings), diffoscope.txt (details of each changed file, when
# diffoscope is installed) and the ISOs' entry listings, iso1.ls and iso2.ls.
#
# Usage: scripts/compare-isos.sh ISO1 ISO2 [work-dir]
#   Exits 0 if the ISOs are identical, 1 if they differ, 2 on a usage error.
#   Needs xorriso and squashfs-tools; diffoscope (diffoscope-minimal) is optional.
set -eu

[ $# -ge 2 ] || { echo "usage: $0 ISO1 ISO2 [work-dir]" >&2; exit 2; }
iso1=$1
iso2=$2
work=${3:-$(mktemp -d)}
for f in "$iso1" "$iso2"; do
    [ -f "$f" ] || { echo "error: $f not found" >&2; exit 2; }
done
mkdir -p "$work"

h1=$(sha256sum "$iso1" | cut -d' ' -f1)
h2=$(sha256sum "$iso2" | cut -d' ' -f1)
echo "1: $h1  $(basename "$iso1")"
echo "2: $h2  $(basename "$iso2")"
if [ "$h1" = "$h2" ]; then
    echo "IDENTICAL: both ISOs have the same SHA-256."
    exit 0
fi
echo "DIFFERENT: the ISOs' SHA-256 differ."

echo
echo "== Whole ISOs"
echo "sizes: $(stat -c %s "$iso1") and $(stat -c %s "$iso2") bytes"
cmp -l "$iso1" "$iso2" 2>/dev/null > "$work/bytes" || true
echo "differing bytes (where both have them): $(wc -l < "$work/bytes")"
echo "differing bytes per 2048-byte sector (count, sector), first 40:"
awk '{print int(($1 - 1) / 2048)}' "$work/bytes" | uniq -c | head -n 40

echo
echo "== Entries on the ISOs with different dates or details"
for n in 1 2; do
    eval "iso=\$iso$n"
    # shellcheck disable=SC2154  # set by eval
    xorriso -indev "$iso" -find / -exec lsdl 2>/dev/null | sort -k9 > "$work/iso$n.ls" || true
done
diff "$work/iso1.ls" "$work/iso2.ls" | grep '^[<>]' || echo "  (none)"

echo
echo "== Files on the ISOs with different contents"
for n in 1 2; do
    eval "iso=\$iso$n"
    rm -rf "$work/tree$n"
    mkdir -p "$work/tree$n"
    xorriso -osirrox on -indev "$iso" -extract / "$work/tree$n" >/dev/null 2>&1 || true
done
(cd "$work/tree1" && find . -type f | sort) > "$work/list"
found=0
while read -r f; do
    if ! cmp -s "$work/tree1/$f" "$work/tree2/$f"; then
        echo "  $f"
        found=1
    fi
done < "$work/list"
[ "$found" = 1 ] || echo "  (none)"

# Most differences are inside the compressed system, so unpack it and compare file by file.
sq1="$work/tree1/live/filesystem.squashfs"
sq2="$work/tree2/live/filesystem.squashfs"
if [ -f "$sq1" ] && [ -f "$sq2" ] && ! cmp -s "$sq1" "$sq2"; then
    for n in 1 2; do
        rm -rf "$work/root$n"
        unsquashfs -no-progress -quiet -d "$work/root$n" "$work/tree$n/live/filesystem.squashfs" >/dev/null 2>&1 || true
        # Listing with numeric owners and full dates, without the leading root path.
        unsquashfs -lln -d '' "$work/tree$n/live/filesystem.squashfs" 2>/dev/null | sort -k6 > "$work/meta$n"
        (cd "$work/root$n" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$work/sums$n"
        # The ISO's copy isn't needed any more, and the space may be.
        rm -f "$work/tree$n/live/filesystem.squashfs"
    done
    echo
    echo "== Inside filesystem.squashfs: files with different contents"
    diff "$work/sums1" "$work/sums2" | sed -n 's/^< [0-9a-f]*  \./  /p' | tee "$work/changed"
    [ -s "$work/changed" ] || echo "  (none)"
    echo
    echo "== Inside filesystem.squashfs: files in only one of them"
    cut -c67- "$work/sums1" > "$work/names1"
    cut -c67- "$work/sums2" > "$work/names2"
    diff "$work/names1" "$work/names2" | grep '^[<>]' || echo "  (none)"
    echo
    echo "== Inside filesystem.squashfs: different permissions, owners, sizes or dates, first 40"
    diff "$work/meta1" "$work/meta2" | grep '^[<>]' > "$work/meta.diff" || true
    if [ -s "$work/meta.diff" ]; then head -n 40 "$work/meta.diff"; else echo "  (none)"; fi
    # Changed text files are usually small (a database, a list): show how, first 40 lines each.
    while read -r f; do
        a="$work/root1$f"
        b="$work/root2$f"
        if [ "$(stat -c %s "$a")" -lt 1048576 ] && grep -Iq . "$a" && grep -Iq . "$b"; then
            echo
            echo "== $f"
            diff -u "$a" "$b" | tail -n +3 | head -n 40 || true
        fi
    done < "$work/changed"
    if command -v diffoscope >/dev/null 2>&1 && [ -s "$work/changed" ]; then
        echo
        echo "Running diffoscope on each changed file (details in diffoscope.txt)..."
        : > "$work/diffoscope.txt"
        while read -r f; do
            diffoscope --text - "$work/root1$f" "$work/root2$f" >> "$work/diffoscope.txt" 2>&1 || true
        done < "$work/changed"
        head -n 60 "$work/diffoscope.txt"
    fi
fi
exit 1
