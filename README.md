# Flutter

[Français](README.fr.md)

Run, reload and build your Flutter apps without leaving the desktop, in a quick actions tab of [Serpantinum](https://github.com/ilyamiro/serpantinum).

![Flutter](preview.png)

- The app runs inside the panel, at the size of a phone, a tablet or a computer
- Creates a new app from a name
- Reload and restart in one click, with the messages of the app at hand
- Finds the projects in your folders and groups their versions
- Builds the APK, installs it on your phone over USB and opens it
- Shows the space used by the builds and cleans them
- Offers the new versions of Flutter and installs them in one click

## Requirements

- Serpantinum 2.8.3 or newer
- `flutter` in the `PATH`, with Linux support (and Android to build APKs)
- The Qt Wayland Compositor module (package `qt6-wayland` on Arch Linux)
- [ski](https://github.com/ilyamiro/Ski) for the **Browse…** button, or `zenity` if ski is not installed
- `jq` and Hyprland, only for the keyboard shortcut and to reuse your keyboard layout
- `adb`, only for **Flash**
- `git`, which Flutter needs too
- `setpriv` and `setsid`, from `util-linux`, already there on most systems

If Flutter is missing, the tab says so and links to the official installation guide. The plugin never installs it by itself.

It asks for three permissions: running programs, to start all of these, the clipboard, for the **Copy** button of the messages, and the network, to look for new versions of Flutter and install them. Without the network permission, the plugin does not look for them and the update button is hidden.

## Install

```sh
serpantinum plugin install Lukinu2011/serpantinum-flutter
```

To update it or remove it:

```sh
serpantinum plugin update lukinu.flutter
serpantinum plugin remove lukinu.flutter
```

## Languages

The plugin follows the language of Serpantinum, which is the system language by default. It is translated into the 26 languages of Serpantinum. For any other language, it is shown in English. Most translations were made with an AI and not checked by a native speaker: corrections are welcome in `i18n`.

## Choose the folders

In the Flutter tab, click the folder button. You can add as many folders as you want:

- **Browse…** opens the ski picker, where you can choose several folders at once;
- the field lets you type a path, then click **Add**;
- the cross removes a folder from the list, without deleting anything on the disk.

The same list is in the settings of the plugin, under **Application folders**, with a semicolon between folders:

```text
~/Apps; ~/Projects; /mnt/disk/My apps
```

The plugin looks at the folders placed directly inside each of them, and no deeper. A project is recognized if it has:

- a `pubspec.yaml` that uses Flutter;
- a `lib/main.dart` file.

### Names and versions

A folder named `app_<name>_<version>` is listed under the name of the app:

| Folder | App | Version |
|---|---|---|
| `app_notes_v2` | notes | v2 |
| `app_notes_v1` | notes | v1 |
| `app_my_game_1.2` | my_game | 1.2 |
| `calculator` | calculator | none |

The versions of an app are grouped, even when they are in different folders. If a version exists twice, its folder is shown in parentheses.

## Use

1. Open the quick actions, then the **Flutter** tab. Click **Run**. A setting starts the app as soon as the tab opens.
2. Choose the app in the first menu. If it has several versions, a second menu appears next to it.
3. Use the buttons:

| Button | Effect |
|---|---|
| **Reload** | Applies your changes and keeps the state of the app |
| **Restart** | Restarts the app with your changes |
| **Run** / **Stop** | Starts or stops the app |
| **Build APK** / **Cancel** | Creates `build/<app folder>.apk`, next to the app folder, or cancels the build |
| **Flash** | Installs the app on the phone connected by USB and opens it. The APK is built first if it is missing or if the code has changed |
| Terminal | Shows the messages of Flutter, the app and the builds |
| Folder | Manages the folders and the keyboard shortcut |
| Copy | Duplicates the selected app to its next version |
| Plus | Creates a new app, see below |
| Open folder | Opens the folder of the APKs in ski, or in the default file manager |
| Broom | Shows the space used by the builds and cleans them, in two clicks. Flutter creates them again when needed; the APKs are kept |
| **Update Flutter to …** | Appears when a new version of Flutter is available, and installs it, see below |

To change the size of the page, choose a format, type the width and the height, or drag the corner of the panel. Double-click that corner to go back to 400 × 700.

The app keeps running when you close the tab. Only one app runs at a time: starting one closes the others.

For **Flash**, turn on USB debugging in the developer options of the phone, connect it by USB, and accept the message on its screen. If the phone has the app signed with another debug key of your computer, that key is used. If it is signed with any other key, Android refuses the update: nothing is uninstalled for you.

### New app

The plus button asks for a name and an organization, then runs `flutter create` for Android and Linux in a new folder, `app_<name>_v1`. Choose where it goes:

- type the location, or pick it with **Browse…**: it is added to your folders if needed;
- a switch puts the versions in a folder named after the app, for example `~/Apps/notes/app_notes_v1`.

If the app exists already, the new one takes the next number, `v2`, `v3` and so on, next to the other versions. An existing project is never changed. The new app joins the list, and the selected one stays the same.

The organization and the name make the Android identifier, for example `com.example.notes`: Google Play refuses `com.example`, so change it if you want to publish the app.

To start from the code you have, the copy button duplicates the selected app to its next version, without the build files. Both versions keep the same Android identifier: on the phone, one replaces the other.

### Update Flutter

The plugin looks for a new version when the tab opens, at most every six hours, in the channel you use. The button then runs `flutter upgrade`, whose messages are in the terminal page. A running app is closed first, and started again after the update.

If files of Flutter were changed, nothing is updated and the plugin says so. Only its `pubspec.lock` files, which Flutter writes itself, are put back to their original state. If Flutter was installed by a package manager, update it with that instead.

A new version of Flutter can need newer Android tools (Gradle, the Android plugin or Kotlin) than those of a project. The build then fails, and the plugin says which one is too old and which version is needed. Flutter names the file to change in the messages.

## Good to know

- In the panel, the app runs as a Linux app: the project needs a `linux` folder (`flutter create --platforms=linux .` adds it), and plugins made only for Android or iOS do not work there. **Flash** shows the real thing on the phone.
- It is drawn by the processor, not the graphics card: heavy animations are slower than on a phone.
- The first run and the first build of a project can take a few minutes.

## Keyboard shortcut

There is none at first. To choose one, click the folder button in the tab, then the button next to **Keyboard shortcut**, and press the keys. The cross removes the shortcut. You can also type it in the settings of the plugin, for example `SUPER + SHIFT + F`: press Enter to save. A notification tells you if the shortcut is invalid or already used.

This needs Hyprland with a Lua configuration. With another compositor, bind this command in its configuration:

```sh
serpantinum plugin ipc lukinu.flutter toggle
```

## Other commands

They are all written `serpantinum plugin ipc lukinu.flutter <command>`:

| Command | Effect |
|---|---|
| `open`, `close`, `toggle` | Opens or closes the tab |
| `shortcut <keys>` | Changes the keyboard shortcut |
| `autostart <true or false>` | Runs the app when the tab opens |
| `start`, `stop` | Starts or stops the app |
| `reload`, `restart` | Reloads or restarts the app |
| `build`, `cancelBuild` | Creates the APK, or cancels it |
| `flash` | Installs the app on the phone |
| `create <name> <organization>` | Creates an app, or its next version, at the last location used |
| `duplicate` | Copies the selected app to its next version |
| `openBuilds` | Opens the folder of the APKs |
| `upgradeFlutter` | Updates Flutter, if a new version was found |
| `log` | Prints the messages |
| `folders` | Lists the folders searched |
| `showPage <page>` | Opens the tab on `folders`, `log`, `builds`, `new`, or `app` |
| `pickFolders` | Opens the folder picker |
| `addFolder <folder>`, `removeFolder <folder>` | Adds or removes a folder |
| `apps` | Lists the projects found |
| `select <folder>` | Selects a project by its folder name or its path |
| `size <width> <height>` | Changes the size of the page |
| `status` | Shows the current state |

## About

Made by Lukinu with the help of Claude, an AI by Anthropic.

## License

[MIT](LICENSE)
