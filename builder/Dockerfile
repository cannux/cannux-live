# SPDX-License-Identifier: GPL-3.0-or-later
#
# cannux-builder: builds Cannux images on your own server, the same way CI does.
# Start it, and it builds one or both editions from cannux-live, copies the ISOs to /out,
# and stops. See README.md in this folder. Needs to run privileged, like CI's build container,
# because live-build mounts filesystems and creates device files while it makes the image.
FROM debian:trixie

LABEL org.opencontainers.image.title="cannux-builder" \
      org.opencontainers.image.description="Builds Cannux images on your own server, the same way CI does" \
      org.opencontainers.image.source="https://github.com/cannux/cannux-live" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"

# The same tools as CI's build job (.github/workflows/build.yml). apt-utils (apt-ftparchive)
# indexes the live medium's own package archive.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      live-build apt-utils xorriso qemu-system-x86 ovmf python3 make git ca-certificates dpkg-dev librsvg2-bin \
 && rm -rf /var/lib/apt/lists/*

# --chmod, because the executable bit can be lost when committing from Windows.
COPY --chmod=0755 cannux-build /usr/local/bin/cannux-build

ENV EDITION=desktop \
    REF=main \
    BOOT_TEST=true \
    SECURE_BOOT_TEST=false \
    KEEP_ISOS=3 \
    REPO=https://github.com/cannux/cannux-live.git

VOLUME ["/build", "/out"]
ENTRYPOINT ["/usr/local/bin/cannux-build"]
