#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Gives the image's boot menus (BIOS and UEFI) the Cannux boot background from cannux-artwork.
#
# live-build uses config/bootloaders/ in place of its own boot loader folder. This copies
# live-build's folder from the build machine, links included (some point to boot loader files
# that only exist once live-build installs them). Trixie's live-build keeps one splash.svg at the
# top and links to it from each boot loader's folder, so links to a background become real
# copies. Then it replaces each background image (splash.png or splash.svg) with Cannux's: the 16:9 or 4:3
# version, whichever is closer, cropped and scaled to the original image's size. Menus, labels and
# layout stay exactly as live-build makes them. It fails if it finds no background to replace, so
# a change in live-build can't silently drop the branding.
#
# Usage: scripts/brand-bootloaders.sh   (after make packages; needs rsvg-convert and python3)
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
lb=${LB_BOOTLOADERS:-/usr/share/live/build/bootloaders}
out=$here/config/bootloaders
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

deb=$(find "$here/config/packages.chroot" -maxdepth 1 -name "cannux-artwork_*.deb" 2>/dev/null | head -n 1)
[ -n "$deb" ] || { echo "error: no cannux-artwork package in config/packages.chroot (run make packages)" >&2; exit 1; }
for shape in 16x9 4x3; do
    dpkg-deb --fsys-tarfile "$deb" | tar -xO "./usr/share/desktop-base/cannux-theme/boot/background-$shape.png" > "$work/$shape.png"
    [ -s "$work/$shape.png" ] || { echo "error: $deb has no boot/background-$shape.png" >&2; exit 1; }
done

# Prints the WIDTH HEIGHT of an SVG file, from its width and height or its viewBox; 640 480 (the
# size syslinux menus use) if it has neither.
svg_size() {
    python3 - "$1" <<'PY'
import re, sys
head = open(sys.argv[1], encoding="utf-8", errors="replace").read(4096)
tag = re.search(r"<svg\b[^>]*>", head, re.S)
tag = tag.group(0) if tag else ""
def num(name):
    m = re.search(r'\b%s\s*=\s*"([0-9.]+)(px)?"' % name, tag)
    return float(m.group(1)) if m else None
w, h = num("width"), num("height")
if not (w and h):
    m = re.search(r'viewBox\s*=\s*"[-0-9.]+[ ,]+[-0-9.]+[ ,]+([0-9.]+)[ ,]+([0-9.]+)"', tag)
    w, h = (float(m.group(1)), float(m.group(2))) if m else (640, 480)
print(round(w), round(h))
PY
}

# Writes an SVG that fills WIDTH x HEIGHT with the closer-shaped background, cropping its edges.
cover_svg() {
    python3 - "$work" "$1" "$2" <<'PY'
import base64, sys
work, w, h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
shape = "16x9" if abs(w / h - 16 / 9) <= abs(w / h - 4 / 3) else "4x3"
data = base64.b64encode(open("%s/%s.png" % (work, shape), "rb").read()).decode()
print('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">'
      '<image href="data:image/png;base64,%s" width="%d" height="%d" preserveAspectRatio="xMidYMid slice"/></svg>'
      % (w, h, w, h, data, w, h))
PY
}

[ -d "$lb" ] || { echo "error: live-build's boot loader folders not found at $lb" >&2; exit 1; }
rm -rf "$out"
mkdir -p "$out"
cp -a "$lb"/. "$out"/

find "$out" \( -type f -o -type l \) \( -name 'splash.png' -o -name 'splash.svg' \) | sort > "$work/list"
# A link to a background becomes a real copy of it, so each boot loader gets its own branded file.
while read -r f; do
    [ -L "$f" ] || continue
    target=$(readlink -f "$f" || true)
    if [ -n "$target" ] && [ -f "$target" ]; then
        rm "$f"
        cp "$target" "$f"
    else
        echo "error: ${f#"$here"/} links to $(readlink "$f"), which doesn't exist" >&2
        exit 1
    fi
done < "$work/list"
count=0
while read -r f; do
    case "$f" in
        *.png)
            size=$(python3 -c 'import struct,sys; d=open(sys.argv[1],"rb").read(24); print(*struct.unpack(">II", d[16:24]))' "$f")
            w=${size% *}
            h=${size#* }
            cover_svg "$w" "$h" > "$work/target.svg"
            rsvg-convert -w "$w" -h "$h" "$work/target.svg" -o "$f"
            echo "branded ${f#"$here"/} (${w}x${h})"
            ;;
        *.svg)
            size=$(svg_size "$f")
            w=${size% *}
            h=${size#* }
            cover_svg "$w" "$h" > "$work/target.svg"
            mv "$work/target.svg" "$f"
            echo "branded ${f#"$here"/} (SVG, ${w}x${h})"
            ;;
    esac
    count=$((count + 1))
done < "$work/list"

if [ "$count" -eq 0 ]; then
    echo "error: no boot menu background (splash.png or splash.svg) found under $lb. Files there:" >&2
    find "$lb" -type f | sed "s|^$lb/|  |" >&2
    exit 1
fi
