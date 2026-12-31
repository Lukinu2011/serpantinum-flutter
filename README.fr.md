# Flutter

[English](README.md)

Lance, recharge et compile tes applications Flutter sans quitter le bureau, dans un onglet des actions rapides de [Serpantinum](https://github.com/ilyamiro/serpantinum).

![Flutter](preview.png)

- L'app tourne dans le panneau, à la taille d'un téléphone, d'une tablette ou d'un ordinateur
- Création d'une nouvelle app à partir d'un nom
- Rechargement et redémarrage en un clic, avec les messages de l'app à portée de main
- Trouve les projets dans tes dossiers et regroupe leurs versions
- Crée l'APK, l'installe sur ton téléphone en USB et l'ouvre
- Montre la place prise par les builds et les nettoie
- Propose les nouvelles versions de Flutter et les installe en un clic

## Ce qu'il faut

- Serpantinum 2.8.3 ou plus récent
- `flutter` accessible dans le `PATH`, avec la prise en charge de Linux (et d'Android pour créer des APK)
- Le module Qt Wayland Compositor (paquet `qt6-wayland` sur Arch Linux)
- [ski](https://github.com/ilyamiro/Ski) pour le bouton **Parcourir…**, ou `zenity` s'il n'est pas installé
- `jq` et Hyprland, seulement pour le raccourci et pour reprendre la disposition du clavier
- `adb`, seulement pour **Flash**
- `git`, dont Flutter a aussi besoin
- `setpriv` et `setsid`, de `util-linux`, déjà présents sur la plupart des systèmes

Si Flutter est absent, l'onglet le signale et propose le guide d'installation officiel. Le plugin ne l'installe jamais lui-même.

Il demande trois permissions : exécuter des programmes, pour lancer tout cela, le presse-papiers, pour le bouton **Copier** des messages, et le réseau, pour chercher les nouvelles versions de Flutter et les installer. Sans la permission réseau, le plugin ne les cherche pas et le bouton de mise à jour est masqué.

## Installer

```sh
serpantinum plugin install Lukinu2011/serpantinum-flutter
```

Pour le mettre à jour ou le supprimer :

```sh
serpantinum plugin update lukinu.flutter
serpantinum plugin remove lukinu.flutter
```

## Langues

Le plugin suit la langue de Serpantinum, qui est celle du système par défaut. Il est traduit dans les 26 langues de Serpantinum. Pour toute autre langue, il s'affiche en anglais. La plupart des traductions ont été faites avec une IA et n'ont pas été relues : les corrections sont les bienvenues dans `i18n`.

## Choisir les dossiers

Dans l'onglet Flutter, clique sur le bouton dossier. Tu peux y mettre autant de dossiers que tu veux :

- **Parcourir…** ouvre le sélecteur de ski, où tu peux choisir plusieurs dossiers à la fois ;
- le champ permet de taper un chemin, puis **Ajouter** ;
- la croix retire un dossier de la liste, sans rien supprimer sur le disque.

La même liste se trouve dans les réglages du plugin, sous **Dossiers des applications**, avec un point-virgule entre les dossiers :

```text
~/Apps; ~/Projets; /mnt/disque/Mes apps
```

Le plugin regarde les dossiers placés directement dans chacun d'eux, sans descendre plus bas. Un projet est reconnu s'il contient :

- un `pubspec.yaml` qui utilise Flutter ;
- un fichier `lib/main.dart`.

### Noms et versions

Un dossier nommé `app_<nom>_<version>` est rangé sous le nom de l'application :

| Dossier | Application | Version |
|---|---|---|
| `app_notes_v2` | notes | v2 |
| `app_notes_v1` | notes | v1 |
| `app_mon_jeu_1.2` | mon_jeu | 1.2 |
| `calculatrice` | calculatrice | aucune |

Les versions d'une même application sont réunies, même si elles sont dans des dossiers différents. Si une version existe à deux endroits, son dossier est indiqué entre parenthèses.

## Utiliser

1. Ouvre les actions rapides, puis l'onglet **Flutter**. Clique sur **Lancer**. Un réglage permet de démarrer l'app dès l'ouverture de l'onglet.
2. Choisis l'application dans le premier menu. Si elle a plusieurs versions, un second menu apparaît à côté.
3. Utilise les boutons :

| Bouton | Effet |
|---|---|
| **Recharger** | Applique tes modifications en gardant l'état de l'app |
| **Redémarrer** | Redémarre l'app avec tes modifications |
| **Lancer** / **Stop** | Démarre ou arrête l'app |
| **Créer l'APK** / **Annuler** | Crée `build/<dossier de l'app>.apk`, à côté du dossier de l'app, ou annule le build |
| **Flasher** | Installe l'app sur le téléphone branché en USB et l'ouvre. L'APK est d'abord créé s'il manque ou si le code a changé |
| Terminal | Affiche les messages de Flutter, de l'app et des builds |
| Dossier | Gère les dossiers et le raccourci clavier |
| Copier | Duplique l'app choisie vers sa version suivante |
| Plus | Crée une nouvelle app, voir plus bas |
| Dossier ouvert | Ouvre le dossier des APK dans ski, ou dans le gestionnaire de fichiers par défaut |
| Balai | Affiche la place prise par les builds et les nettoie, en deux clics. Flutter les recrée au besoin ; les APK sont conservés |
| **Mettre à jour Flutter vers …** | Apparaît quand une nouvelle version de Flutter est disponible, et l'installe, voir plus bas |

Pour changer la taille de la page, choisis un format, saisis la largeur et la hauteur, ou fais glisser le coin du panneau. Un double-clic sur ce coin remet la taille à 400 × 700.

L'app continue de tourner quand tu fermes l'onglet. Une seule app tourne à la fois : en lancer une ferme les autres.

Pour **Flasher**, active le débogage USB dans les options pour développeurs du téléphone, branche-le en USB et accepte le message sur son écran. Si l'app du téléphone est signée avec une autre clé de débogage de ton ordinateur, c'est cette clé qui sert. Si elle est signée avec une clé inconnue, Android refuse la mise à jour : rien n'est désinstallé à ta place.

### Nouvelle app

Le bouton plus demande un nom et une organisation, puis lance `flutter create` pour Android et Linux dans un nouveau dossier, `app_<nom>_v1`. Choisis où il va :

- tape l'emplacement, ou choisis-le avec **Parcourir…** : il s'ajoute à tes dossiers si besoin ;
- un interrupteur range les versions dans un dossier au nom de l'app, par exemple `~/Apps/notes/app_notes_v1`.

Si l'app existe déjà, la nouvelle prend le numéro suivant, `v2`, `v3`, etc., à côté des autres versions. Un projet existant n'est jamais modifié. La nouvelle app s'ajoute à la liste, et l'app choisie reste la même.

L'organisation et le nom forment l'identifiant Android, par exemple `com.example.notes` : Google Play refuse `com.example`, change-le donc si tu veux publier l'app.

Pour partir du code que tu as déjà, le bouton copier duplique l'app choisie vers sa version suivante, sans les fichiers de build. Les deux versions gardent le même identifiant Android : sur le téléphone, l'une remplace l'autre.

### Mettre à jour Flutter

Le plugin cherche une nouvelle version à l'ouverture de l'onglet, au plus toutes les six heures, dans le canal que tu utilises. Le bouton lance alors `flutter upgrade`, dont les messages sont dans la page du terminal. Une app en marche est d'abord fermée, puis relancée après la mise à jour.

Si des fichiers de Flutter ont été modifiés, rien n'est mis à jour et le plugin le signale. Seuls ses fichiers `pubspec.lock`, que Flutter écrit lui-même, sont remis dans leur état d'origine. Si Flutter a été installé par un gestionnaire de paquets, mets-le à jour avec celui-ci.

Une nouvelle version de Flutter peut demander des outils Android (Gradle, le plugin Android ou Kotlin) plus récents que ceux d'un projet. Le build échoue alors, et le plugin indique l'outil trop ancien et la version nécessaire. Flutter donne le fichier à modifier dans les messages.

## Bon à savoir

- Dans le panneau, l'app tourne comme une app Linux : le projet a besoin d'un dossier `linux` (`flutter create --platforms=linux .` l'ajoute), et les plugins réservés à Android ou iOS n'y marchent pas. **Flash** montre le résultat réel sur le téléphone.
- Elle est dessinée par le processeur, pas par la carte graphique : les grosses animations sont plus lentes que sur un téléphone.
- Le premier lancement et le premier build d'un projet peuvent prendre quelques minutes.

## Raccourci clavier

Il n'y en a pas au départ. Pour en choisir un, clique sur le bouton dossier de l'onglet, puis sur le bouton à côté de **Raccourci clavier**, et appuie sur les touches. La croix retire le raccourci. Tu peux aussi l'écrire dans les réglages du plugin, par exemple `SUPER + SHIFT + F` : appuie sur Entrée pour enregistrer. Une notification te prévient si le raccourci est invalide ou déjà pris.

Il faut Hyprland avec une configuration en Lua. Avec un autre compositeur, associe cette commande à une touche dans sa configuration :

```sh
serpantinum plugin ipc lukinu.flutter toggle
```

## Autres commandes

Elles s'écrivent toutes `serpantinum plugin ipc lukinu.flutter <commande>` :

| Commande | Effet |
|---|---|
| `open`, `close`, `toggle` | Ouvre ou ferme l'onglet |
| `shortcut <touches>` | Change le raccourci clavier |
| `autostart <true ou false>` | Lance l'app à l'ouverture de l'onglet |
| `start`, `stop` | Démarre ou arrête l'app |
| `reload`, `restart` | Recharge ou redémarre l'app |
| `build`, `cancelBuild` | Crée l'APK, ou l'annule |
| `flash` | Installe l'app sur le téléphone |
| `create <nom> <organisation>` | Crée une app, ou sa version suivante, au dernier emplacement utilisé |
| `duplicate` | Copie l'app choisie vers sa version suivante |
| `openBuilds` | Ouvre le dossier des APK |
| `upgradeFlutter` | Met Flutter à jour, si une nouvelle version a été trouvée |
| `log` | Affiche les messages |
| `folders` | Liste les dossiers parcourus |
| `showPage <page>` | Ouvre l'onglet sur `folders`, `log`, `builds`, `new` ou `app` |
| `pickFolders` | Ouvre le sélecteur de dossiers |
| `addFolder <dossier>`, `removeFolder <dossier>` | Ajoute ou retire un dossier |
| `apps` | Liste les projets trouvés |
| `select <dossier>` | Choisit un projet par son nom de dossier ou son chemin |
| `size <largeur> <hauteur>` | Change la taille de la page |
| `status` | Affiche l'état actuel |

## À propos

Fait par Lukinu avec l'aide de Claude, une IA d'Anthropic.

## Licence

[MIT](LICENSE)
