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

> **Status: not started.** This repository is part of the [Cannux launch plan](https://github.com/cannux/cannux). Nothing here is ready to use yet.

## What it is

The `live-build` configuration that produces the Cannux live and installer ISO, using the Calamares installer. Every ISO is built by a public pipeline, boot-tested in QEMU, and published with a software bill of materials (SBOM) and signed checksums, so anyone can see exactly how a release was made.

All build logic lives in plain scripts. The CI workflow files only call them, so the build runs the same on any CI or on your own machine.

## Using it

Planned for Phase 7. The first release will be the Cannux 0.1 Tech Preview.

## Contributing

Contributions are welcome. Please read the [contributing guide](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) and the [security policy](https://github.com/cannux/.github/blob/main/SECURITY.md) and follow the [code of conduct](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). All commits must be signed.

## Licence

[GNU General Public License v3.0](LICENCE)

---

<details>
<summary><strong>Français</strong></summary>

<br>

**cannux-live** : Configuration live-build de l'image ISO d'installation de Cannux, compilée et testée publiquement.

> **État : pas encore commencé.** Ce dépôt fait partie du [plan de lancement de Cannux](https://github.com/cannux/cannux). Rien n'est encore prêt à utiliser.

#### Description

La configuration `live-build` qui produit l'image ISO autonome et d'installation de Cannux, avec l'installateur Calamares. Chaque ISO est compilée par un processus public, testée au démarrage dans QEMU et publiée avec une nomenclature logicielle (SBOM) et des sommes de contrôle signées, pour que chacun puisse voir exactement comment une version a été produite.

Toute la logique de compilation se trouve dans des scripts simples. Les fichiers de flux CI ne font que les appeler : la compilation fonctionne donc de la même façon sur n'importe quel système CI ou sur votre propre machine.

#### Utilisation

Prévu à la phase 7. La première version sera l'aperçu technique Cannux 0.1.

#### Contribuer

Les contributions sont les bienvenues. Veuillez lire le [guide de contribution](https://github.com/cannux/.github/blob/main/CONTRIBUTING.md) et la [politique de sécurité](https://github.com/cannux/.github/blob/main/SECURITY.md) et respecter le [code de conduite](https://github.com/cannux/.github/blob/main/CODE_OF_CONDUCT.md). Toutes les validations (commits) doivent être signées.

#### Licence

[Licence publique générale GNU v3.0](LICENCE)

</details>

<p align="center"><sub>Part of <a href="https://cannux.ca/">Cannux</a>, a community-run sovereign Canadian Linux distribution · Not affiliated with the Government of Canada</sub></p>
