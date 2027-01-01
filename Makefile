# SPDX-License-Identifier: GPL-3.0-or-later
# Builds the Cannux test images. All build logic lives here and in scripts/, so CI only calls make:
# the same commands work on any CI system or on a Debian 13 machine (as root).
#
# VARIANT chooses the image (variants/README.md): minimal (the default) or desktop, for example
# "make build VARIANT=desktop". Run "make clean" before switching variants.
#
#   make packages   build the Cannux packages pinned in packages/sources (part of make build)
#   make build      build the ISO (needs root, live-build, and network access to Debian mirrors)
#   make test       boot the ISO in QEMU and wait for the system to come up
#   make sbom       write the software bill of materials for the ISO
#   make checksums  write SHA256SUMS for the ISO and SBOM
#   make clean      remove build output

# The release being built (RELEASE file). Test builds are labelled <release>-dev; CI adds the commit.
RELEASE := $(shell cat RELEASE)
CANNUX_VERSION ?= $(RELEASE)-dev
# Pin the build time to the last commit, so two builds of the same commit can match bit for bit.
SOURCE_DATE_EPOCH ?= $(shell git log -1 --format=%ct 2>/dev/null || date +%s)
VARIANT ?= minimal
CANNUX_VARIANT := $(VARIANT)
export CANNUX_VERSION SOURCE_DATE_EPOCH CANNUX_VARIANT
# The same time zone and language for every build, wherever it runs. Dates written into the
# image (live-build's BUILD_ID in /etc/os-release) and the order of sorted lists follow them: a
# build on a machine set to Toronto time differed from CI's, in UTC, by that one line. Unraid, for
# one, passes its own time zone to every container.
TZ := UTC
LC_ALL := C.UTF-8
export TZ LC_ALL

ifeq ($(wildcard variants/$(VARIANT)/packages.list.chroot),)
$(error unknown VARIANT "$(VARIANT)": see variants/README.md)
endif

ISO   = cannux-$(VARIANT)-$(CANNUX_VERSION)-amd64.hybrid.iso
SBOM  = cannux-$(VARIANT)-$(CANNUX_VERSION)-amd64.sbom.cdx.json

.PHONY: all config packages build test test-secure-boot sbom checksums clean bootloaders

all: build sbom checksums

config:
	@# live-build silently ignores auto/* scripts that aren't executable and falls back to its
	@# defaults (Debian testing), so restore the bits (checkouts on Windows often lose them)
	@# and refuse to build if the Cannux configuration didn't take effect.
	chmod +x auto/config auto/build auto/clean config/hooks/normal/*.hook.chroot config/hooks/normal/*.hook.binary scripts/*.sh scripts/*.py config/includes.chroot/usr/lib/cannux/boot-check
	@# live-build keeps the system it built last time; building another variant on top of it would
	@# mix the two.
	@if [ -f .build/cannux-variant ] && [ "$$(cat .build/cannux-variant)" != "$(VARIANT)" ]; then \
	  echo "error: the last build was the $$(cat .build/cannux-variant) variant; run make clean first" >&2; exit 1; fi
	cp variants/$(VARIANT)/packages.list.chroot config/package-lists/variant.list.chroot
	rm -f config/package-lists/variant-*.list.binary
	for list in variants/$(VARIANT)/*.list.binary; do \
	  [ ! -f "$$list" ] || cp "$$list" "config/package-lists/variant-$$(basename "$$list")"; \
	done
	printf '%s\n' "$(VARIANT)" > config/includes.chroot/usr/lib/cannux/image-variant
	@# The files copied into the image keep their dates, and the build only pulls dates newer than
	@# SOURCE_DATE_EPOCH back to it, so an older checkout (such as cannux-builder's reused one)
	@# gave them older dates than a fresh clone. Give them all the build's date.
	@# Git keeps only the executable bit; the other permissions come from the umask of whoever
	@# checked out, and would be copied into the image. Give them all the usual ones.
	chmod -R u=rwX,go=rX config/includes.chroot
	find config/includes.chroot -exec touch -h -d "@$(SOURCE_DATE_EPOCH)" {} +
	lb config
	mkdir -p .build && printf '%s\n' "$(VARIANT)" > .build/cannux-variant
	@grep -Eq '^LB_DISTRIBUTION(_CHROOT)?="trixie"' config/bootstrap || { echo "error: lb config did not apply auto/config (distribution is not trixie)" >&2; exit 1; }

# Cannux's own packages, built from the commits pinned in packages/sources. live-build installs
# everything in config/packages.chroot/ into the image, in place of Debian's version.
packages:
	@# The usual umask for the packages' files too, whoever builds (see auto/build).
	umask 022 && sh scripts/build-packages.sh config/packages.chroot
	@# The image's os-release (from base-files) must describe the release in the RELEASE file.
	@v=$$(dpkg-deb --fsys-tarfile config/packages.chroot/base-files_*.deb | tar -xO ./usr/lib/os-release | sed -n 's/^VERSION_ID="\(.*\)"$$/\1/p'); \
	  [ "$$v" = "$(RELEASE)" ] || { echo "error: base-files says VERSION_ID=$$v, but RELEASE is $(RELEASE)" >&2; exit 1; }

# Boot menus with the Cannux background from cannux-artwork (needs the packages built first).
bootloaders: packages
	umask 022 && sh scripts/brand-bootloaders.sh
	@# The boot loader files are copied from live-build's install on the build machine, with that
	@# install's dates, which live-build only brings back to SOURCE_DATE_EPOCH when they're newer.
	@# On a machine where live-build was installed before the commit (such as cannux-builder's
	@# image), folders like boot/grub/live-theme kept the older date and the ISO differed from CI's.
	@# The branded backgrounds are written with the build machine's umask; use the usual permissions.
	chmod -R u=rwX,go=rX config/bootloaders
	find config/bootloaders -exec touch -h -d "@$(SOURCE_DATE_EPOCH)" {} +

build: config packages bootloaders
	lb build
	@test -f $(ISO) || { echo "error: $(ISO) was not produced; see build.log" >&2; exit 1; }
	@ls -l $(ISO)

test:
	sh scripts/boot-test.sh $(ISO)

# Boots the ISO through UEFI firmware with Secure Boot enforced (needs the ovmf package).
test-secure-boot:
	sh scripts/secure-boot-test.sh $(ISO)

# live-build writes the installed-package list next to the ISO.
PACKAGES = $(firstword $(wildcard cannux-$(VARIANT)-$(CANNUX_VERSION)-amd64*.packages))

sbom:
	@test -n "$(PACKAGES)" || { echo "error: no .packages file next to the ISO; build first" >&2; exit 1; }
	python3 scripts/sbom.py --packages $(PACKAGES) \
	  --version $(CANNUX_VERSION)-$(VARIANT) --iso $(ISO) --out $(SBOM)

checksums:
	sha256sum $(ISO) $(SBOM) > SHA256SUMS
	cat SHA256SUMS

clean:
	lb clean
	# live-build keeps the bootstrapped base system in cache/bootstrap and reuses it, with that
	# first build's details (BUILD_ID in /etc/os-release), so a reused folder built a different
	# image from a fresh one. Start each build from a fresh bootstrap; downloaded packages stay.
	rm -rf cache/bootstrap
	rm -f SHA256SUMS *.sbom.cdx.json config/packages.chroot/*.deb
	rm -rf config/bootloaders
	rm -f config/package-lists/variant.list.chroot config/package-lists/variant-*.list.binary config/includes.chroot/usr/lib/cannux/image-variant .build/cannux-variant
