#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Write a CycloneDX software bill of materials (SBOM) for a Cannux image.

Input is the package list live-build writes next to the ISO (<image>.packages, the output of
`dpkg-query -W` in the image: one "name<TAB>version" line per installed package). Output is a
CycloneDX 1.6 JSON file listing every Debian package and version in the image.

The output is deterministic: the timestamp comes from SOURCE_DATE_EPOCH and the serial number is
derived from the ISO's hash, so two identical builds produce identical SBOMs.
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import sys
import uuid
from pathlib import Path
from urllib.parse import quote

DEBIAN_RELEASE = "13"


def read_packages(path: Path) -> list[tuple[str, str, str]]:
    """Parse dpkg-query -W output into (name, version, arch)."""
    pkgs = []
    for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        if not line.strip():
            continue
        parts = line.split("\t")
        if len(parts) != 2:
            raise ValueError(f"{path}:{n}: expected 'name<TAB>version', got {line!r}")
        name, version = parts[0].strip(), parts[1].strip()
        arch = ""  # dpkg-query -W only shows the architecture for multi-arch packages
        if ":" in name:
            name, arch = name.split(":", 1)
        pkgs.append((name, version, arch))
    return sorted(set(pkgs))


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def purl(name: str, version: str, arch: str) -> str:
    # Packages Cannux builds itself carry "cannux" in their version (e.g. 13.8+deb13u8cannux1).
    vendor = "cannux" if "cannux" in version else "debian"
    qualifiers = (f"arch={arch}&" if arch else "") + f"distro=debian-{DEBIAN_RELEASE}"
    return f"pkg:deb/{vendor}/{quote(name, safe='')}@{quote(version, safe='')}?{qualifiers}"


def build(packages: list[tuple[str, str, str]], version: str, iso: Path | None) -> dict:
    epoch = int(os.environ.get("SOURCE_DATE_EPOCH", "0")) or int(dt.datetime.now(dt.timezone.utc).timestamp())
    timestamp = dt.datetime.fromtimestamp(epoch, dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    image = {
        "type": "operating-system",
        "bom-ref": f"cannux@{version}",
        "name": "Cannux",
        "version": version,
        "description": f"Cannux test image, based on Debian {DEBIAN_RELEASE}",
        "supplier": {"name": "Cannux project", "url": ["https://cannux.ca"]},
    }
    seed = f"cannux-{version}"
    if iso is not None and iso.exists():
        digest = sha256(iso)
        image["hashes"] = [{"alg": "SHA-256", "content": digest}]
        seed += f"-{digest}"

    components = []
    for name, ver, arch in packages:
        ref = purl(name, ver, arch)
        components.append({
            "type": "library",
            "bom-ref": ref,
            "name": name,
            "version": ver,
            "purl": ref,
            "supplier": {"name": "Debian"},
        })

    return {
        "bomFormat": "CycloneDX",
        "specVersion": "1.6",
        "serialNumber": f"urn:uuid:{uuid.uuid5(uuid.NAMESPACE_URL, 'https://cannux.ca/sbom/' + seed)}",
        "version": 1,
        "metadata": {
            "timestamp": timestamp,
            "component": image,
            "tools": {"components": [{"type": "application", "name": "cannux-live sbom.py"}]},
        },
        "components": components,
        "dependencies": [{"ref": image["bom-ref"], "dependsOn": [c["bom-ref"] for c in components]}],
    }


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--packages", required=True, help="the .packages file live-build wrote")
    ap.add_argument("--version", required=True, help="Cannux version, e.g. 0.1.0")
    ap.add_argument("--iso", help="the ISO, to record its SHA-256")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    pkgs = read_packages(Path(args.packages))
    if not pkgs:
        print("error: no packages found", file=sys.stderr)
        return 1
    bom = build(pkgs, args.version, Path(args.iso) if args.iso else None)
    Path(args.out).write_text(json.dumps(bom, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {args.out}: {len(pkgs)} packages.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
