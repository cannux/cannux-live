<p align="center">
  <a href="https://cannux.ca/">
    <img src="https://cannux.ca/images/Tuque.svg" alt="Tuque, the Cannux mascot" width="96">
  </a>
</p>

<h1 align="center">cannux-live</h1>

<p align="center">
  live-build configuration for the Cannux installer ISO, built and boot-tested in the open.<br>
  <a href="https://cannux.ca/">cannux.ca</a> ·
  <a href="https://github.com/cannux/cannux">Main repository</a> ·
  <a href="https://cannux.ca/fr/">Français</a>
</p>

> **Status: test images.** Every push builds two unsigned Debian 13 test images, minimal and desktop, and boot-tests both. The desktop image includes the installer, which is still being tested: don't install a test image on a computer you rely on.

## What it is

The `live-build` configuration that produces the Cannux live and installer ISO, using the Calamares installer. Every ISO is built by a public pipeline, boot-tested in QEMU, and published with a software bill of materials (SBOM) and signed checksums, so anyone can see exactly how a release was made.

All build logic lives in plain scripts. The CI workflow files only call them, so the build runs the same on any CI or on your own machine.

## Using it

### Download a test image

Open the latest successful [**Build ISO** run](https://github.com/cannux/cannux-live/actions/workflows/build.yml) and download a `cannux-minimal-…-amd64` or `cannux-desktop-…-amd64` artifact. Each contains the ISO, its software bill of materials (`.sbom.cdx.json`, CycloneDX) and `SHA256SUMS`. Artifacts are kept for 14 days.

Try it in a virtual machine, or write it to a USB stick. Both start in English (French available) as user `cannux`: minimal at a text console, desktop at the GNOME desktop.

| Variant | What's in it |
| --- | --- |
| **minimal** | The Cannux base system, with systemd-networkd and the boot messages on screen. |
| **desktop** | The same, plus the GNOME desktop with a taskbar (decision 0002), NetworkManager, Firefox ESR and Chromium with privacy defaults, printing, Bluetooth, firmware for common hardware, Tuque's boot screen, and the installer ("Install Cannux", from [cannux-installer](https://github.com/cannux/cannux-installer)). Its boot menu offers "Try Cannux" and "Install Cannux", which opens the installer as soon as the desktop appears. |

Each variant is described in [`variants/`](variants/README.md).

**What test images are, and aren't:**

- **Not signed.** Release signing never happens on GitHub-hosted runners. Check downloads against `SHA256SUMS` from the same run.
- **The installer is being tested.** Install only on virtual machines or spare computers for now.
- **Cannux on top of Debian.** The system identifies itself as Cannux 0.1 (juniper) through the [`cannux-base-files`](https://github.com/cannux/cannux-base-files) package. Everything else comes from Debian 13 unchanged.

### Build it yourself

On Debian 13, as root:

```sh
apt install live-build apt-utils xorriso qemu-system-x86 ovmf python3 make git ca-certificates dpkg-dev librsvg2-bin
export CANNUX_VERSION="$(cat RELEASE)-dev+git$(git rev-parse --short=7 HEAD)"   # the same version as CI's builds
make build                          # about 10 to 20 minutes
make sbom checksums
make test                           # boots the ISO in QEMU
```

That builds the minimal variant. For another one, add `VARIANT=desktop` to each command, and run `make clean` first when switching.

### Build on your own server

[`builder/`](builder/README.md) is a container that builds images on your own server, such as Unraid, the same way CI does: press Start, and it builds the edition and commit you chose, boot-tests it, copies the ISO where a test VM can boot it, and stops. It's published as `ghcr.io/cannux/cannux-builder`, with an Unraid template. See [`builder/README.md`](builder/README.md) to set it up.

| File | What it does |
| --- | --- |
| `auto/config` | The live-build configuration: Debian 13, amd64, packages from `deb.debian.org` |
| `config/package-lists/` | The packages every variant has |
| `variants/` | What each variant adds: its packages (see `variants/README.md`) |
| `config/hooks/` | Small setup steps: inside the image (`*.hook.chroot`: locales, networking, the boot screen, the boot check), and on the finished boot medium (`*.hook.binary`: the desktop image's Try and Install boot entries) |
| `packages/sources` | Cannux's own packages, each pinned to an exact commit of its repository |
| `scripts/build-packages.sh` | Builds those packages from source for the image |
| `scripts/brand-bootloaders.sh` | Gives the boot menus (BIOS and UEFI) the Cannux background from `cannux-artwork` |
| `Makefile` | Every build step; CI only calls `make` |
| `scripts/boot-test.sh` | Boots the ISO in QEMU and waits for the system to report it's up |
| `scripts/sbom.py` | Writes the CycloneDX SBOM from the image's package list |
| `scripts/reproducibility-check.sh` | Builds twice and checks both ISOs are identical |
| `scripts/compare-isos.sh` | Compares two ISOs and, if they differ, reports where: bytes, files, dates, and file by file inside the system |
| `builder/` | A container that builds images on your own server, such as Unraid (see `builder/README.md`) |

### Cannux packages

`packages/sources` lists the packages Cannux builds itself, each pinned to a full commit ID. `make build` fetches exactly that commit, builds the `.deb` and has live-build install it in place of Debian's version. To move the image to a newer version of a package, change its commit in a pull request.

### Checks

- **Build ISO** runs on every push and pull request, once per variant: build, SBOM, checksums, then two QEMU boot tests. The first loads the kernel directly; the second boots the ISO through UEFI firmware with Secure Boot enforced and Microsoft's keys enrolled, as on most PCs, so shim, GRUB and the kernel must all be properly signed (`make test-secure-boot`, needs the `ovmf` package). The boot test starts the image's own kernel and initrd directly with a serial console, and passes when the system writes `CANNUX-BOOT-OK` once fully started. It does not yet test the boot menu.
- **Reproducibility** runs weekly and on demand, once per variant: two clean builds of the same commit, compared byte for byte. Builds fetch packages from the live Debian mirror, so the two builds run back to back.
- **Cross-machine reproducibility** runs weekly and on demand, once per variant: the same commit built at the same time on two deliberately different setups, then compared. One is like CI's build; the other uses cannux-builder's published image and its entry point, in an aged checkout with a stale bootstrap, another time zone, language, host name and umask, and shuffled folder listings (disorderfs). The Reproducibility check can't catch something the build machine leaks into the image, since it leaks the same way into both builds; this one can. If the ISOs differ, its report shows where. To compare a CI build with your own, run `scripts/compare-isos.sh ci.iso local.iso` (needs `xorriso` and `squashfs-tools`).

## Contributing

Contributions are welcome. Please read the [contributing guide](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) and the [security policy](https://github.com/cannux/.github/blob/main/SECURITY.md) and follow the [code of conduct](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). All commits must be signed.

## Licence

[GNU General Public License v3.0](LICENCE)

---

<details>
<summary><strong>Français</strong></summary>

<br>

**cannux-live** : Configuration live-build de l'image ISO d'installation de Cannux, compilée et testée publiquement.

> **État : images de test.** Chaque envoi produit deux images de test Debian 13 non signées, minimale et bureau, puis les teste au démarrage. L'image de bureau comprend l'installateur, encore en test : n'installez pas une image de test sur un ordinateur dont vous dépendez.

#### Description

La configuration `live-build` qui produit l'image ISO autonome et d'installation de Cannux, avec l'installateur Calamares. Chaque ISO est compilée par un processus public, testée au démarrage dans QEMU et publiée avec une nomenclature logicielle (SBOM) et des sommes de contrôle signées, pour que chacun puisse voir exactement comment une version a été produite.

Toute la logique de compilation se trouve dans des scripts simples. Les fichiers de flux CI ne font que les appeler : la compilation fonctionne donc de la même façon sur n'importe quel système CI ou sur votre propre machine.

#### Utilisation

Ouvrez la plus récente exécution réussie de [**Build ISO**](https://github.com/cannux/cannux-live/actions/workflows/build.yml) et téléchargez un artefact `cannux-minimal-…-amd64` ou `cannux-desktop-…-amd64`. Chacun contient l'image ISO, sa nomenclature logicielle (`.sbom.cdx.json`, CycloneDX) et `SHA256SUMS`. Les artefacts sont conservés 14 jours. Les deux images démarrent en anglais (le français est disponible), avec l'utilisateur `cannux` : la minimale sur une console texte, celle de bureau sur le bureau GNOME. La variante **minimal** est le système de base de Cannux, avec systemd-networkd et les messages de démarrage à l'écran. La variante **desktop** y ajoute le bureau GNOME avec une barre des tâches (décision 0002), NetworkManager, Firefox ESR et Chromium avec des réglages de confidentialité, l'impression, le Bluetooth, les micrologiciels du matériel courant, l'écran de démarrage de Tuque et l'installateur (« Installer Cannux », de [cannux-installer](https://github.com/cannux/cannux-installer)); son menu de démarrage propose « Essayer Cannux » et « Installer Cannux », qui ouvre l'installateur dès que le bureau apparaît. Chaque variante est décrite dans [`variants/`](variants/README.md).

**Ce que sont les images de test, et ce qu'elles ne sont pas :**

- **Non signées.** La signature des versions n'a jamais lieu sur des exécuteurs hébergés par GitHub. Vérifiez les téléchargements avec le fichier `SHA256SUMS` de la même exécution.
- **L'installateur est en test.** Pour l'instant, installez seulement sur des machines virtuelles ou des ordinateurs de rechange.
- **Cannux par-dessus Debian.** Le système se présente comme Cannux 0.1 (juniper) grâce au paquet [`cannux-base-files`](https://github.com/cannux/cannux-base-files). Tout le reste provient de Debian 13 sans changement.

Pour compiler vous-même, sous Debian 13, en tant que root :

```sh
apt install live-build apt-utils xorriso qemu-system-x86 ovmf python3 make git ca-certificates dpkg-dev librsvg2-bin
export CANNUX_VERSION="$(cat RELEASE)-dev+git$(git rev-parse --short=7 HEAD)"   # la même version que les compilations de la CI
make build                          # de 10 à 20 minutes environ
make sbom checksums
make test                           # démarre l'image dans QEMU
```

Cela compile la variante minimale. Pour une autre, ajoutez `VARIANT=desktop` à chaque commande, et lancez `make clean` avant de changer de variante.

#### Compiler sur votre propre serveur

[`builder/`](builder/README.md) est un conteneur qui compile les images sur votre propre serveur, comme Unraid, de la même façon que la CI : appuyez sur Start, et il compile l'édition et la validation choisies, teste l'image au démarrage, copie l'ISO là où une machine virtuelle de test peut la démarrer, puis s'arrête. Il est publié sous le nom `ghcr.io/cannux/cannux-builder`, avec un modèle pour Unraid. Voyez [`builder/README.md`](builder/README.md#cannux-builder-1) pour l'installer.

**Vérifications :** le flux **Build ISO** s'exécute à chaque envoi et demande de tirage, pour chaque variante (il démarre aussi l'image avec le démarrage sécurisé, Secure Boot, imposé, comme sur la plupart des PC : `make test-secure-boot`) : compilation, nomenclature, sommes de contrôle, puis test de démarrage dans QEMU. Le flux **Reproducibility** s'exécute chaque semaine et sur demande, pour chaque variante : deux compilations propres du même commit, comparées octet par octet. Le flux **Cross-machine reproducibility** s'exécute chaque semaine et sur demande, pour chaque variante : le même commit compilé en même temps sur deux environnements volontairement différents (l'un comme la CI, l'autre avec l'image publiée de cannux-builder, une copie de travail vieillie, un autre fuseau horaire, une autre langue, un autre nom d'hôte, un autre umask et un ordre de listage des dossiers mélangé), puis comparé. Il détecte ce que la machine de compilation laisse passer dans l'image, ce que l'autre vérification ne peut pas voir. Pour comparer une image de la CI avec la vôtre : `scripts/compare-isos.sh ci.iso locale.iso` (nécessite `xorriso` et `squashfs-tools`).

#### Contribuer

Les contributions sont les bienvenues. Veuillez lire le [guide de contribution](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) et la [politique de sécurité](https://github.com/cannux/.github/blob/main/SECURITY.md) et respecter le [code de conduite](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). Toutes les validations (commits) doivent être signées.

#### Licence

[Licence publique générale GNU v3.0](LICENCE)

</details>

<p align="center"><sub>Part of <a href="https://cannux.ca/">Cannux</a>, a community-run sovereign Canadian Linux distribution · Not affiliated with the Government of Canada</sub></p>
