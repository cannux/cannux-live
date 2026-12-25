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

> **Status: test images.** Every push builds an unsigned Debian 13 test image and boot-tests it. There's no desktop or installer yet, and test images are not for everyday use.

## What it is

The `live-build` configuration that produces the Cannux live and installer ISO, using the Calamares installer. Every ISO is built by a public pipeline, boot-tested in QEMU, and published with a software bill of materials (SBOM) and signed checksums, so anyone can see exactly how a release was made.

All build logic lives in plain scripts. The CI workflow files only call them, so the build runs the same on any CI or on your own machine.

## Using it

### Download a test image

Open the latest successful [**Build ISO** run](https://github.com/cannux/cannux-live/actions/workflows/build.yml) and download the `cannux-…-amd64` artifact. It contains the ISO, its software bill of materials (`.sbom.cdx.json`, CycloneDX) and `SHA256SUMS`. Artifacts are kept for 14 days.

Try it in a virtual machine, or write it to a USB stick. It boots to a text console in English (French locale available), as user `cannux`.

**What test images are, and aren't:**

- **Not signed.** Release signing never happens on GitHub-hosted runners. Check downloads against `SHA256SUMS` from the same run.
- **No desktop or installer yet.** They come once the default desktop is chosen (decision 0002).
- **Cannux on top of Debian.** The system identifies itself as Cannux 0.1 (juniper) through the [`cannux-base-files`](https://github.com/cannux/cannux-base-files) package. Everything else comes from Debian 13 unchanged.

### Build it yourself

On Debian 13, as root:

```sh
apt install live-build xorriso qemu-system-x86 python3 make git
make build                          # about 10 to 20 minutes
make sbom checksums
make test                           # boots the ISO in QEMU
```

| File | What it does |
| --- | --- |
| `auto/config` | The live-build configuration: Debian 13, amd64, packages from `deb.debian.org` |
| `config/package-lists/` | The packages in the image |
| `config/hooks/` | Small setup steps run inside the image (locales, the boot check) |
| `packages/sources` | Cannux's own packages, each pinned to an exact commit of its repository |
| `scripts/build-packages.sh` | Builds those packages from source for the image |
| `scripts/brand-bootloaders.sh` | Gives the boot menus (BIOS and UEFI) the Cannux background from `cannux-artwork` |
| `Makefile` | Every build step; CI only calls `make` |
| `scripts/boot-test.sh` | Boots the ISO in QEMU and waits for the system to report it's up |
| `scripts/sbom.py` | Writes the CycloneDX SBOM from the image's package list |
| `scripts/reproducibility-check.sh` | Builds twice and checks both ISOs are identical |

### Cannux packages

`packages/sources` lists the packages Cannux builds itself, each pinned to a full commit ID. `make build` fetches exactly that commit, builds the `.deb` and has live-build install it in place of Debian's version. To move the image to a newer version of a package, change its commit in a pull request.

### Checks

- **Build ISO** runs on every push and pull request: build, SBOM, checksums, then a QEMU boot test. The boot test starts the image's own kernel and initrd directly with a serial console, and passes when the system writes `CANNUX-BOOT-OK` once fully started. It does not yet test the boot menu.
- **Reproducibility** runs weekly and on demand: two clean builds of the same commit, compared byte for byte. Builds fetch packages from the live Debian mirror, so the two builds run back to back.

## Contributing

Contributions are welcome. Please read the [contributing guide](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) and the [security policy](https://github.com/cannux/.github/blob/main/SECURITY.md) and follow the [code of conduct](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). All commits must be signed.

## Licence

[GNU General Public License v3.0](LICENCE)

---

<details>
<summary><strong>Français</strong></summary>

<br>

**cannux-live** : Configuration live-build de l'image ISO d'installation de Cannux, compilée et testée publiquement.

> **État : images de test.** Chaque envoi produit une image de test Debian 13 non signée, puis la teste au démarrage. Il n'y a pas encore de bureau ni d'installateur, et les images de test ne sont pas destinées à un usage courant.

#### Description

La configuration `live-build` qui produit l'image ISO autonome et d'installation de Cannux, avec l'installateur Calamares. Chaque ISO est compilée par un processus public, testée au démarrage dans QEMU et publiée avec une nomenclature logicielle (SBOM) et des sommes de contrôle signées, pour que chacun puisse voir exactement comment une version a été produite.

Toute la logique de compilation se trouve dans des scripts simples. Les fichiers de flux CI ne font que les appeler : la compilation fonctionne donc de la même façon sur n'importe quel système CI ou sur votre propre machine.

#### Utilisation

Ouvrez la plus récente exécution réussie de [**Build ISO**](https://github.com/cannux/cannux-live/actions/workflows/build.yml) et téléchargez l'artefact `cannux-…-amd64`. Il contient l'image ISO, sa nomenclature logicielle (`.sbom.cdx.json`, CycloneDX) et `SHA256SUMS`. Les artefacts sont conservés 14 jours. L'image démarre sur une console texte en anglais (la langue française est disponible), avec l'utilisateur `cannux`.

**Ce que sont les images de test, et ce qu'elles ne sont pas :**

- **Non signées.** La signature des versions n'a jamais lieu sur des exécuteurs hébergés par GitHub. Vérifiez les téléchargements avec le fichier `SHA256SUMS` de la même exécution.
- **Pas encore de bureau ni d'installateur.** Ils viendront une fois le bureau par défaut choisi (décision 0002).
- **Cannux par-dessus Debian.** Le système se présente comme Cannux 0.1 (juniper) grâce au paquet [`cannux-base-files`](https://github.com/cannux/cannux-base-files). Tout le reste provient de Debian 13 sans changement.

Pour compiler vous-même, sous Debian 13, en tant que root :

```sh
apt install live-build xorriso qemu-system-x86 python3 make git
make build                          # de 10 à 20 minutes environ
make sbom checksums
make test                           # démarre l'image dans QEMU
```

**Vérifications :** le flux **Build ISO** s'exécute à chaque envoi et demande de tirage : compilation, nomenclature, sommes de contrôle, puis test de démarrage dans QEMU. Le flux **Reproducibility** s'exécute chaque semaine et sur demande : deux compilations propres du même commit, comparées octet par octet.

#### Contribuer

Les contributions sont les bienvenues. Veuillez lire le [guide de contribution](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) et la [politique de sécurité](https://github.com/cannux/.github/blob/main/SECURITY.md) et respecter le [code de conduite](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). Toutes les validations (commits) doivent être signées.

#### Licence

[Licence publique générale GNU v3.0](LICENCE)

</details>

<p align="center"><sub>Part of <a href="https://cannux.ca/">Cannux</a>, a community-run sovereign Canadian Linux distribution · Not affiliated with the Government of Canada</sub></p>
