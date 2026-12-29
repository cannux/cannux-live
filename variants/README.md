# Image variants

`cannux-live` builds more than one image from the same configuration. Everything in `config/` is
shared; each folder here holds what one variant adds:

| Variant | What it is |
| --- | --- |
| `minimal` | The base system with no desktop, managed by systemd-networkd. The default, and the image CI boot-tests on every push. |
| `desktop` | The Cannux desktop edition (`cannux-desktop` and `cannux-firmware`, decisions 0008 and 0009): NetworkManager, sound, Bluetooth, printing, Firefox ESR and Chromium, firmware and CPU microcode, and Tuque's boot screen. The desktop environment and the installer are added once the default desktop is chosen (decision 0002). |
| `desktop-gnome`, `desktop-plasma` | **Temporary**, for choosing the default desktop (decision 0002): the desktop edition with GNOME or KDE Plasma, its login screen and Cannux's wallpaper (`config/hooks/normal/0600-cannux-desktop-test.hook.chroot`). CI builds and boot-tests them on every push, but doesn't check they're reproducible. Both are removed once the desktop is chosen. |

In each folder, `packages.list.chroot` lists the packages the variant adds. `make config` copies it
to `config/package-lists/variant.list.chroot`, and writes the variant's name to
`/usr/lib/cannux/image-variant` in the image, where the hooks and the boot test read it.

Build one with `make build VARIANT=desktop`. Run `make clean` before switching variants:
live-build reuses the previous build's system otherwise, and `make config` refuses to mix them.
