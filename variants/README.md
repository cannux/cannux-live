# Image variants

`cannux-live` builds more than one image from the same configuration. Everything in `config/` is
shared; each folder here holds what one variant adds:

| Variant | What it is |
| --- | --- |
| `minimal` | The base system with no desktop, managed by systemd-networkd. The default, and the image CI boot-tests on every push. |
| `desktop` | The Cannux desktop edition (`cannux-desktop` and `cannux-firmware`, decisions 0008 and 0009): NetworkManager, sound, Bluetooth, printing, Firefox ESR and Chromium, firmware and CPU microcode, and Tuque's boot screen, the GNOME desktop with Cannux's defaults (decision 0002), and the installer (`calamares-settings-cannux`). |

In each folder, `packages.list.chroot` lists the packages the variant adds. `make config` copies it
to `config/package-lists/variant.list.chroot`. Optional `*.list.binary` files list packages for the
live medium's own package archive instead (`/pool` on the ISO, not installed in the live system),
copied to `config/package-lists/variant-*.list.binary`: the desktop variant's hold the boot loader
packages the installer needs to work without a network, in two lists because the EFI and BIOS
packages can't be installed together. `make config` also writes the variant's name to
`/usr/lib/cannux/image-variant` in the image, where the hooks and the boot test read it.

Build one with `make build VARIANT=desktop`. Run `make clean` before switching variants:
live-build reuses the previous build's system otherwise, and `make config` refuses to mix them.
