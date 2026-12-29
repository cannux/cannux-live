# cannux-builder

*[Français plus bas](#cannux-builder-1)*

Builds Cannux test images on your own server, the same way CI does: the same Debian 13 container, the same tools and the same `make` steps. Start it, and it builds the edition and commit you chose, boot-tests the image, copies it where a test VM can boot it, and stops. Nothing to download from GitHub, and later builds reuse live-build's package cache, so they're faster.

The image is published as `ghcr.io/cannux/cannux-builder` by the [Builder image workflow](../.github/workflows/builder.yml), and rebuilt every week so its Debian base stays current.

## On Unraid

1. **Add the template.** Copy [`unraid/cannux-builder.xml`](unraid/cannux-builder.xml) to the flash drive as `config/plugins/dockerMan/templates-user/my-cannux-builder.xml` (over the network, the `flash` share). Then, in the Docker tab, choose **Add Container** and pick **cannux-builder** from the Template list.
2. **Check the folders.** The **Build folder** must be on a pool or disk (`/mnt/cache/appdata/cannux-builder` by default; change `cache` if your pool has another name), never under `/mnt/user`: the build needs device files and hard links, which user shares don't support. It takes several GB per edition. The **ISO folder** is the `isos` share by default.
3. **Choose what to build:** the edition (desktop, minimal or all), the commit or branch (`main` by default), and whether to boot-test it. Then **Apply**. Unraid starts it straight away, so the first build begins.
4. **Watch it** with the container's log icon. A build takes 15 to 30 minutes, longer the first time while the caches fill. The container stops by itself when it's done, or when something fails, with the reason at the end of the log. Every build's log is also kept in the build folder's `logs` folder.
5. **Point your test VM** at `/mnt/user/isos/cannux-desktop-latest.iso`, once. Each build replaces it; a running VM keeps its old copy until it restarts.

To build again, press **Start**. To build another commit, edit the container, change **Commit or branch**, and **Apply**. Leave **Autostart** off, or it would build every time the server starts.

Each build is kept as `cannux-<edition>-<commit>.iso`, with its `SHA256SUMS` and SBOM, and only the newest three of each edition are kept (**Builds to keep**).

## Anywhere else with Docker

```sh
docker run --rm --privileged --cpu-shares=128 \
  -v /srv/cannux-builder:/build -v /srv/isos:/out \
  -e EDITION=desktop -e REF=main \
  ghcr.io/cannux/cannux-builder
```

The settings are environment variables: `EDITION` (`desktop`, `minimal` or `all`), `REF`, `BOOT_TEST` and `SECURE_BOOT_TEST` (`true` or `false`), `KEEP_ISOS` (`0` keeps all) and `REPO`. To build the image yourself: `docker build -t cannux-builder builder`.

## What it can and can't affect

The container must run **privileged**, as CI's build container does, because live-build mounts filesystems and creates device files while it makes the image. Privileged containers aren't isolated from the server, so run it only with code you trust: by default it builds the official cannux-live repository, using Debian's packages. It writes only to its two folders, and runs at the lowest CPU and disk priority (`--cpu-shares=128`, `nice` and `ionice`), so other containers come first. If you want it fully isolated, run it in a VM with Docker instead.

## Checking a build against CI

Built from the same commit, your image should have the same SHA-256 checksum as the one in that commit's CI run (`SHA256SUMS` in its artifact), as long as Debian hasn't published an update in between.

---

# cannux-builder

Compile des images de test de Cannux sur votre propre serveur, de la même façon que la CI : le même conteneur Debian 13, les mêmes outils et les mêmes étapes `make`. Démarrez-le, et il compile l'édition et la validation choisies, teste l'image au démarrage, la copie là où une machine virtuelle de test peut la démarrer, puis s'arrête. Rien à télécharger depuis GitHub, et les compilations suivantes réutilisent le cache de paquets de live-build : elles sont donc plus rapides.

L'image est publiée sous le nom `ghcr.io/cannux/cannux-builder` par le [flux Builder image](../.github/workflows/builder.yml), et recompilée chaque semaine pour que sa base Debian reste à jour.

## Sur Unraid

1. **Ajoutez le modèle.** Copiez [`unraid/cannux-builder.xml`](unraid/cannux-builder.xml) sur la clé USB de démarrage, sous `config/plugins/dockerMan/templates-user/my-cannux-builder.xml` (par le réseau, le partage `flash`). Puis, dans l'onglet Docker, choisissez **Add Container** et sélectionnez **cannux-builder** dans la liste des modèles.
2. **Vérifiez les dossiers.** Le **dossier de compilation** (*Build folder*) doit se trouver sur un pool ou un disque (`/mnt/cache/appdata/cannux-builder` par défaut; changez `cache` si votre pool porte un autre nom), jamais sous `/mnt/user` : la compilation a besoin de fichiers de périphériques et de liens physiques, que les partages utilisateur ne prennent pas en charge. Il occupe plusieurs Go par édition. Le **dossier des ISO** (*ISO folder*) est le partage `isos` par défaut.
3. **Choisissez quoi compiler :** l'édition (desktop, minimal ou all), la validation ou la branche (`main` par défaut), et s'il faut la tester au démarrage. Puis **Apply**. Unraid le démarre aussitôt : la première compilation commence.
4. **Suivez-la** avec l'icône du journal du conteneur. Une compilation prend de 15 à 30 minutes, davantage la première fois, le temps de remplir les caches. Le conteneur s'arrête tout seul une fois terminé, ou en cas d'échec, avec la raison à la fin du journal. Le journal de chaque compilation est aussi conservé dans le dossier `logs` du dossier de compilation.
5. **Pointez votre machine virtuelle de test** vers `/mnt/user/isos/cannux-desktop-latest.iso`, une fois pour toutes. Chaque compilation la remplace; une machine virtuelle en marche garde son ancienne copie jusqu'à son redémarrage.

Pour compiler de nouveau, appuyez sur **Start**. Pour compiler une autre validation, modifiez le conteneur, changez **Commit or branch**, puis **Apply**. Laissez **Autostart** désactivé, sinon il compilerait à chaque démarrage du serveur.

Chaque compilation est conservée sous le nom `cannux-<édition>-<validation>.iso`, avec son `SHA256SUMS` et sa nomenclature, et seules les trois plus récentes de chaque édition sont gardées (**Builds to keep**).

## Ailleurs, avec Docker

```sh
docker run --rm --privileged --cpu-shares=128 \
  -v /srv/cannux-builder:/build -v /srv/isos:/out \
  -e EDITION=desktop -e REF=main \
  ghcr.io/cannux/cannux-builder
```

Les réglages sont des variables d'environnement : `EDITION` (`desktop`, `minimal` ou `all`), `REF`, `BOOT_TEST` et `SECURE_BOOT_TEST` (`true` ou `false`), `KEEP_ISOS` (`0` garde tout) et `REPO`. Pour compiler l'image vous-même : `docker build -t cannux-builder builder`.

## Ce qu'il peut toucher, et ce qu'il ne peut pas

Le conteneur doit être **privilégié**, comme le conteneur de compilation de la CI, parce que live-build monte des systèmes de fichiers et crée des fichiers de périphériques en fabriquant l'image. Un conteneur privilégié n'est pas isolé du serveur : ne l'utilisez qu'avec du code de confiance. Par défaut, il compile le dépôt officiel cannux-live, avec les paquets de Debian. Il n'écrit que dans ses deux dossiers, et fonctionne à la plus basse priorité de processeur et de disque (`--cpu-shares=128`, `nice` et `ionice`), pour que les autres conteneurs passent en premier. Pour l'isoler complètement, exécutez-le plutôt dans une machine virtuelle dotée de Docker.

## Comparer une compilation à celle de la CI

Compilée à partir de la même validation, votre image devrait avoir la même somme de contrôle SHA-256 que celle de l'exécution CI de cette validation (`SHA256SUMS` dans son artefact), tant que Debian n'a pas publié de mise à jour entre-temps.
