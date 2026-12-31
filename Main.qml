import QtQuick
import Quickshell
import qs.sdk

// Runs `flutter run` and receives the window of the app in a small Wayland compositor.
PluginMain {
    id: root

    readonly property bool allowed: plugin !== null && plugin.permissions.has("exec")
    // Needed to look for a new version of Flutter and to install it.
    readonly property bool online: allowed && plugin.permissions.has("network")

    // Folders to search, separated by semicolons in the setting.
    readonly property string folderSetting: String(plugin ? plugin.setting("folder", "") : "")
    readonly property var folders: {
        const list = folderSetting.split(";").map(fullPath).filter(path => path !== "");
        return list.filter((path, i) => list.indexOf(path) === i);
    }
    // Folders of the setting that do not exist.
    property var missing: []

    // Full paths of the projects found, by name, then from the newest version to the oldest.
    property var apps: []
    property bool scanned: false
    property bool scanning: false
    property bool scanAgain: false
    // One entry per app: { name, versions: [{ label, folder }] }.
    readonly property var groups: {
        const list = [];
        for (const folder of apps) {
            const info = parseName(baseName(folder));
            let group = list.find(g => g.name === info.name);
            if (!group) list.push(group = { "name": info.name, "versions": [] });
            group.versions.push({ "label": info.version || tr("no_version"), "folder": folder });
        }
        // The same version in two places: say which one, with the full path if needed.
        for (const group of list) {
            for (const place of [path => baseName(parentDir(path)), parentDir]) {
                const labels = group.versions.map(v => v.label);
                const same = group.versions.filter(v => labels.filter(label => label === v.label).length > 1);
                for (const v of same) v.label = (parseName(baseName(v.folder)).version || tr("no_version")) + " (" + place(v.folder) + ")";
            }
        }
        return list;
    }
    readonly property var group: groups.find(g => g.versions.some(v => v.folder === app)) || null

    // The selected project.
    property string app: ""
    readonly property string appName: baseName(app)

    // Tabs on screen now, one per monitor at most.
    property var shownTabs: []
    readonly property bool tabShown: shownTabs.length > 0

    function noteTab(tab, shown) {
        const others = shownTabs.filter(other => other && other !== tab);
        shownTabs = shown ? others.concat([tab]) : others;
    }

    // Page shown instead of the app: "folders", "log", "builds", "new", or empty.
    property string page: ""

    // The app that runs.
    property var flutterJob: null
    // The app starts once the other ones are closed.
    property bool launching: false
    readonly property bool running: launching || flutterJob !== null
    property bool relaunch: false
    property bool ready: false
    property bool failed: false
    // False once the user has stopped the app: opening the tab does not start it again.
    property bool wanted: true
    property string statusKey: "stopped"
    property var statusArgs: ({})
    readonly property string status: tr(statusKey, statusArgs)
    // Shown in place of the app when something failed.
    property var lines: []
    // Lines that wait to be shown, so that a talkative app does not slow the shell down.
    property var newLines: []
    property var newLogLines: []
    // Messages of Flutter, the app, the builds and the installation.
    property var logLines: []

    // Size of the page of the app, in logical pixels.
    property int pageWidth: 400
    property int pageHeight: 700

    // Unique name: Qt stops the whole shell if the socket exists already.
    readonly property string socket: "serp-flutter-" + Date.now() + "-" + Math.floor(Math.random() * 1e6)
    // Outlives the plugin for a moment, see onUnloading.
    property var compositor: null
    // The tab lets go of the picture and the pointer before the app is closed:
    // Qt can crash the shell when they belong to an app that is gone.
    property bool detached: false
    readonly property var shellSurface: compositor && !detached ? compositor.shellSurface : null
    readonly property bool appShown: shellSurface !== null && compositor.shown
    // The app was started again because its window did not come.
    property bool retried: false
    property bool flutterMissing: false
    // False when the plugin is turned off: the tab lets go of the app.
    property bool alive: true

    // Build of the APK, then its installation.
    property var buildJob: null
    property var flashJob: null
    readonly property bool building: buildJob !== null
    readonly property bool flashing: flashJob !== null
    property string buildProject: ""
    property bool flashAfterBuild: false
    property bool buildFailed: false
    property string buildKey: ""
    property var buildArgs: ({})
    readonly property string buildStatus: buildKey === "" ? "" : tr(buildKey, buildArgs)
    // Creation of a new project.
    property var createJob: null
    readonly property bool creating: createJob !== null
    // Why the last creation was refused, shown in its form.
    property string createError: ""
    readonly property string organization: String(plugin ? plugin.setting("org", "com.example") : "")
    // Newer version of Flutter, empty if there is none.
    property string newFlutter: ""
    property bool checkingFlutter: false
    property real flutterChecked: 0
    // Update of Flutter. It waits for the app to close, then starts it again.
    property var upgradeJob: null
    property bool upgradeWaiting: false
    readonly property bool upgrading: upgradeWaiting || upgradeJob !== null
    // What the form of a new project holds, kept while its folder is picked.
    property string newName: ""
    property string newPlace: ""
    property bool newInFolder: false
    // Size in KiB of the build folder of each project.
    property var buildSizes: ({})

    readonly property bool canBind: plugin !== null && plugin.shell.compositor === "hyprland"
    readonly property string shortcut: normalizeShortcut(String(plugin ? plugin.setting("shortcut", "") : ""))
    // True while the tab waits for the keys of the new shortcut.
    property bool recording: false

    // Text in the language of the shell, else in English.
    function tr(key, args) {
        const text = plugin ? plugin.t(key) : key;
        return text.replace(/\{(\w+)\}/g, (all, name) => args && args[name] !== undefined ? args[name] : all);
    }

    function script(name, args) {
        return ["sh", plugin.path + "/scripts/" + name + ".sh"].concat(args || []);
    }

    function addLog(line) {
        newLogLines.push(line);
        if (!flushTimer.running) flushTimer.start();
    }

    function flushLines() {
        flushTimer.stop();
        if (newLines.length > 0) lines = lines.concat(newLines).slice(-60);
        if (newLogLines.length > 0) logLines = logLines.concat(newLogLines).slice(-500);
        newLines = [];
        newLogLines = [];
    }

    function clearLines() {
        newLines = [];
        lines = [];
    }

    // Without colors and spaces at the end.
    function clean(raw) {
        return raw.replace(/\x1b\[[0-9;]*m/g, "").replace(/\s+$/, "");
    }

    // ---- Paths and names

    function fullPath(path) {
        const home = Quickshell.env("HOME");
        const text = path.trim().replace(/^~(?=\/|$)/, home).replace(/\/+$/, "");
        return text === "" || text.startsWith("/") ? text : home + "/" + text;
    }

    function shortPath(path) {
        const home = Quickshell.env("HOME");
        return path === home || path.startsWith(home + "/") ? "~" + path.slice(home.length) : path;
    }

    function baseName(path) {
        return path.slice(path.lastIndexOf("/") + 1);
    }

    function parentDir(path) {
        return path.slice(0, path.lastIndexOf("/"));
    }

    // app_<name>_<version> gives a name and a version, else the name is the folder's.
    function parseName(folder) {
        const match = folder.match(/^app_(.+)_(v?\d+(?:\.\d+)*)$/i);
        return match ? { "name": match[1], "version": match[2] } : { "name": folder, "version": "" };
    }

    function compareApps(a, b) {
        const x = parseName(baseName(a)), y = parseName(baseName(b));
        if (x.name !== y.name) return x.name.localeCompare(y.name);
        const numbers = version => version.replace(/^v/i, "").split(".").map(Number);
        const p = numbers(x.version), q = numbers(y.version);
        for (let i = 0; i < Math.max(p.length, q.length); i++) {
            if ((p[i] || 0) !== (q[i] || 0)) return (q[i] || 0) - (p[i] || 0);
        }
        return a.localeCompare(b);
    }

    // ---- Folders

    function saveFolders(list) {
        plugin.setSetting("folder", list.map(shortPath).join("; "));
    }

    // Also takes several folders separated by semicolons.
    function addFolder(text) {
        const added = text.split(";").map(fullPath).filter(path => path !== "" && folders.indexOf(path) < 0);
        if (added.length > 0) saveFolders(folders.concat(added));
    }

    function removeFolder(path) {
        const target = fullPath(path);
        if (folders.indexOf(target) >= 0) saveFolders(folders.filter(folder => folder !== target));
    }

    // ski gives file:// addresses, zenity gives paths.
    function pickedPaths(text) {
        return text.split("\n").map(line => line.startsWith("file://") ? decodeURIComponent(line.slice(7)) : line)
            .filter(path => path.startsWith("/") && path.indexOf(";") < 0);
    }

    // The panel holds the keyboard: it is closed for the choice, then opened again.
    function pickFolders() {
        page = "folders";
        pick(paths => addFolder(paths.join(";")));
    }

    function pickPlace() {
        page = "new";
        pick(paths => newPlace = shortPath(paths[0]));
    }

    function pick(use) {
        const started = plugin.exec(script("pick", [tr("pick_title"), tr("add")]), (code, out) => {
            const paths = pickedPaths(out);
            if (paths.length > 0) use(paths);
            if (code === 127) plugin.notify("Flutter", tr("no_program", { "name": "zenity" }));
            openTab();
        });
        if (started) closeTab();
    }

    function scan() {
        if (!allowed) return;
        if (scanning) {
            scanAgain = true;
            return;
        }
        scanning = plugin.exec(script("scan", folders), (code, out) => {
            scanning = false;
            if (scanAgain) {
                scanAgain = false;
                scan();
                return;
            }
            const found = out.split("\n");
            noteFlutter(found.indexOf("!flutter") < 0);
            missing = found.filter(line => line.startsWith("?")).map(line => line.slice(1));
            const list = found.filter(line => line.startsWith("/")).sort(compareApps);
            if (JSON.stringify(list) !== JSON.stringify(apps)) apps = list;
            if (list.indexOf(app) < 0 && !running) {
                const saved = plugin.setting("app", "");
                app = list.indexOf(saved) >= 0 ? saved : list[0] || "";
            }
            scanned = true;
        });
    }

    // ---- The app

    function setStatus(key, args) {
        statusArgs = args || {};
        statusKey = key;
    }

    function fail(key, args) {
        failed = true;
        setStatus(key, args);
    }

    function noteFlutter(found) {
        const before = flutterMissing;
        flutterMissing = !found;
        if (running) return;
        if (!found) {
            fail("no_program", { "name": "flutter" });
        } else if (before) {
            failed = false;
            setStatus("stopped");
            if (tabShown) Qt.callLater(autoStart);
        }
    }

    // again: the same launch goes on, after a change of app or a window that did not come.
    function start(again) {
        if (running || upgrading || !scanned) return;
        if (again !== true) retried = false;
        wanted = true;
        failed = false;
        clearLines();
        if (!allowed) {
            fail("denied");
            return;
        }
        if (flutterMissing) {
            fail("no_program", { "name": "flutter" });
            return;
        }
        if (app === "") {
            fail("no_app");
            lines = [folders.length === 0 ? tr("no_folder_help") : tr("no_project_in", { "folders": folders.map(shortPath).join(", ") })];
            return;
        }
        setStatus("compiling");
        launching = true;
        // Only one app runs at a time.
        plugin.exec(script("close-apps"), () => {
            if (!launching) return;
            launching = false;
            runFlutter();
        });
    }

    function autoStart() {
        if (wanted && !flutterMissing && folders.length > 0 && plugin.setting("autostart", false) === true) start();
    }

    function runFlutter() {
        detached = false;
        flutterJob = plugin.run(["setpriv", "--pdeathsig", "TERM", "--"].concat(script("run", [app, socket])), {
            "input": true,
            "onLine": readLine,
            "onErrorLine": readLine,
            "onExit": flutterEnded
        });
        if (!flutterJob) fail("denied");
    }

    function flutterEnded(code) {
        quitTimer.stop();
        quitDelay.stop();
        windowTimer.stop();
        flutterJob = null;
        ready = false;
        if (compositor) compositor.forgetApp();
        if (relaunch) {
            relaunch = false;
            start(true);
            return;
        }
        if (code === 127) flutterMissing = true;
        if (code === 127 || code === -1) fail("no_program", { "name": code === -1 ? "setpriv" : "flutter" });
        else if (!allowed) fail("denied");
        else if (wanted) fail("closed");
        else setStatus("stopped");
        // Its folder was removed while it ran.
        if (apps.indexOf(app) < 0) scan();
        if (allowed) plugin.exec(script("close-apps"));
    }

    function stop() {
        wanted = false;
        relaunch = false;
        if (launching) {
            launching = false;
            setStatus("stopped");
        }
        quit();
    }

    // The tab lets go of the app first, see detached.
    function quit() {
        if (!flutterJob) return;
        windowTimer.stop();
        detached = true;
        quitDelay.restart();
    }

    // "q" lets Flutter close the app. A signal would stop Flutter and leave the app open.
    function closeFlutter() {
        if (!flutterJob) return;
        if (ready) {
            flutterJob.write("q");
            quitTimer.restart();
        } else {
            forceQuit();
        }
    }

    function forceQuit() {
        if (!flutterJob) return;
        flutterJob.stop();
        flutterEnded(0);
    }

    function send(key, text) {
        if (!ready || detached) return;
        failed = false;
        clearLines();
        setStatus(text);
        flutterJob.write(key);
    }

    function reload() {
        send("r", tr("reloading"));
    }

    function restart() {
        send("R", tr("restarting"));
    }

    function readLine(raw) {
        const line = clean(raw);
        if (line === "") return;
        newLines.push(line);
        addLog(line);
        if (/^Flutter run key commands/.test(line)) {
            ready = true;
            succeed("running");
            if (!detached) windowTimer.restart();
        } else if (/^Reloaded /.test(line)) {
            succeed("reloaded");
        } else if (/^Restarted application/.test(line)) {
            succeed("restarted");
        } else if (/Try again after fixing|Hot reload was rejected|(^|: )Error: /.test(line)) {
            fail("error");
        }
    }

    function succeed(key) {
        failed = false;
        setStatus(key);
    }

    // Flutter says that the app runs, but its window did not come: one more try, then a message.
    function checkWindow() {
        if (!ready || detached || appShown) return;
        if (!compositor || !compositor.hasOutput) {
            windowTimer.restart();
        } else if (retried) {
            fail("no_window");
        } else {
            retried = true;
            relaunch = true;
            setStatus("compiling");
            quit();
        }
    }

    // A running app is replaced by the new one.
    function selectApp(path) {
        if (path === app || apps.indexOf(path) < 0) return;
        app = path;
        plugin.setSetting("app", path);
        wanted = true;
        if (flutterJob) {
            setStatus("switching");
            retried = false;
            relaunch = true;
            quit();
        } else if (!launching) {
            clearLines();
            if (flutterMissing) return;
            failed = false;
            setStatus("stopped");
            autoStart();
        }
    }

    // Selects the newest version of the app.
    function selectGroup(name) {
        const target = groups.find(g => g.name === name);
        if (target && target !== group) selectApp(target.versions[0].folder);
    }

    function selectVersion(label) {
        const target = group ? group.versions.find(v => v.label === label) : null;
        if (target) selectApp(target.folder);
    }

    function resizePage(width, height, save) {
        pageWidth = Math.max(200, Math.min(3840, Math.round(width)));
        pageHeight = Math.max(200, Math.min(2160, Math.round(height)));
        if (save) plugin.setSetting("page", [pageWidth, pageHeight]);
        if (compositor) compositor.pageSize = Qt.size(pageWidth, pageHeight);
    }

    // ---- Builds

    function setBuild(key, args) {
        buildArgs = args || {};
        buildKey = key;
    }

    function build() {
        if (app === "" || !idle) return;
        flashAfterBuild = false;
        startBuild(app);
    }

    function startBuild(path) {
        const name = baseName(path);
        const folder = parentDir(path) + "/build";
        const log = [];
        const read = raw => {
            const line = clean(raw);
            if (line === "") return;
            log.push(line);
            addLog(line);
        };
        buildFailed = false;
        buildProject = path;
        // Its own process group, stopped as a whole by the script.
        buildJob = plugin.run(["setpriv", "--pdeathsig", "TERM", "--", "setsid"].concat(script("build", [path, folder, name + ".apk"])), {
            "onLine": read,
            "onErrorLine": read,
            "onExit": code => {
                buildJob = null;
                const flashNow = flashAfterBuild && code === 0;
                flashAfterBuild = false;
                if (flashNow) {
                    startFlash(path, true);
                    return;
                }
                endJob(code, code === 0 ? "built" : "build_failed", { "app": name, "file": "build/" + name + ".apk" }, log, shortPath(folder));
            }
        });
        if (buildJob) setBuild("building", { "app": name });
        else setBuild("denied");
    }

    // Why Flutter refused the Android tools of the project, too old for it, else empty.
    function outdatedTool(log) {
        for (const line of log) {
            const match = line.match(/Your project's (.+?) version \((.+?)\) is lower than Flutter's minimum supported version of (\d+(?:\.\d+)*)/);
            if (match) return tr("tool_outdated", { "tool": match[1], "version": match[2], "minimum": match[3] });
        }
        return "";
    }

    function endJob(code, key, args, log, detail) {
        const reason = key === "build_failed" ? outdatedTool(log) : "";
        if (code === 127) {
            flutterMissing = true;
            setBuild("no_program", { "name": "flutter" });
        } else {
            buildFailed = ["build_failed", "flash_failed", "flash_signature", "flutter_failed", "flutter_changed"].indexOf(key) >= 0;
            if (buildFailed) {
                clearLines();
                lines = log.slice(-60).concat(reason ? [reason] : []);
            }
            setBuild(key, args);
        }
        plugin.notify(buildStatus, key === "flash_signature" ? tr("flash_signature_text") : reason ? reason : buildFailed ? log.slice(-3).join("\n") : detail);
    }

    function cancelBuild() {
        if (!buildJob) return;
        buildJob.stop();
        buildJob = null;
        flashAfterBuild = false;
        setBuild("build_cancelled", { "app": baseName(buildProject) });
    }

    // Installs the app on the phone, after a build if the code has changed.
    function flash() {
        if (app === "" || !idle) return;
        startFlash(app, false);
    }

    function startFlash(path, built) {
        const name = baseName(path);
        const log = [];
        let device = "";
        const read = raw => {
            const line = clean(raw);
            if (line === "") return;
            if (line.startsWith("DEVICE ")) {
                device = line.slice(7);
                setBuild("flash_install", { "app": name });
                return;
            }
            log.push(line);
            addLog(line);
        };
        buildFailed = false;
        flashJob = plugin.run(script("flash", [path, parentDir(path) + "/build/" + name + ".apk", built ? "built" : ""]), {
            "onLine": read,
            "onErrorLine": read,
            "onExit": code => {
                flashJob = null;
                if (code === 20) {
                    flashAfterBuild = true;
                    startBuild(path);
                    return;
                }
                const key = { "0": "flash_done", "10": "flash_none", "11": "flash_auth", "12": "no_program", "13": "flash_signature" }[code] || "flash_failed";
                endJob(code, key, { "app": name, "device": device, "name": "adb" }, log, "");
            }
        });
        if (flashJob) setBuild("flash_search");
        else setBuild("denied");
    }

    // ---- Update of Flutter

    // Looks for a new version when the tab opens, at most every six hours.
    function checkFlutter() {
        if (!online || flutterMissing || checkingFlutter || upgrading || Date.now() - flutterChecked < 6 * 3600 * 1000) return;
        checkingFlutter = plugin.exec(script("upgrade", ["check"]), (code, out) => {
            checkingFlutter = false;
            // Without network, the next opening tries again.
            if (code !== 0 || upgrading) return;
            flutterChecked = Date.now();
            const match = out.match(/^VERSION (\S+)/m);
            newFlutter = match ? match[1] : "";
        }, { "timeout": 120000 });
    }

    // Flutter cannot be replaced while it runs an app.
    function upgradeFlutter() {
        if (!online || !idle || newFlutter === "") return;
        if (running) {
            upgradeWaiting = true;
            setBuild("flutter_updating", { "version": newFlutter });
            stop();
        } else {
            startUpgrade(false);
        }
    }

    function startUpgrade(startAgain) {
        // The permission was removed while the app was closing.
        if (!online) {
            upgradeWaiting = false;
            setBuild("");
            if (startAgain) start();
            return;
        }
        const version = newFlutter;
        const log = [];
        const read = raw => {
            const line = clean(raw);
            if (line === "") return;
            log.push(line);
            addLog(line);
        };
        buildFailed = false;
        upgradeJob = plugin.run(script("upgrade"), {
            "onLine": read,
            "onErrorLine": read,
            "onExit": code => {
                upgradeJob = null;
                if (code === 0) newFlutter = "";
                endJob(code, code === 0 ? "flutter_updated" : code === 30 ? "flutter_changed" : "flutter_failed", { "version": version }, log, "");
                if (code === 0 && startAgain) start();
            }
        });
        upgradeWaiting = false;
        if (upgradeJob) setBuild("flutter_updating", { "version": version });
        else setBuild("denied");
    }

    // ---- New project

    function validName(name) {
        return /^[a-z][a-z0-9_]*$/.test(name);
    }

    function validOrganization(org) {
        return /^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/.test(org);
    }

    // The number after the highest one of this app, in all the folders.
    function nextVersion(name) {
        const versions = apps.map(path => parseName(baseName(path))).filter(info => info.name === name);
        return versions.reduce((top, info) => Math.max(top, parseInt(info.version.replace(/^v/i, "")) || 0), 0) + 1;
    }

    // Where a new app goes: next to its other versions, else to the place of the form.
    function newTarget(name) {
        const known = groups.find(g => g.name === name);
        return known ? { "place": parentDir(known.versions[0].folder), "sub": "" }
            : { "place": fullPath(newPlace), "sub": newInFolder ? name : "" };
    }

    function newPath(name) {
        const target = newTarget(name);
        return target.place + (target.sub ? "/" + target.sub : "") + "/app_" + name + "_v" + nextVersion(name);
    }

    readonly property bool idle: allowed && !creating && !building && !flashing && !upgrading

    function canCreate(name, org) {
        const place = newTarget(name).place;
        return idle && !flutterMissing && validName(name) && validOrganization(org) && place !== "" && place.indexOf(";") < 0;
    }

    function createApp(name, org) {
        if (!canCreate(name, org)) return;
        const target = newTarget(name);
        const known = groups.some(g => g.name === name);
        makeVersion(target, name, ["new", org], () => {
            plugin.setSetting("org", org);
            if (!known) {
                plugin.setSetting("place", shortPath(target.place));
                plugin.setSetting("inFolder", newInFolder);
            }
            newName = "";
            if (page === "new") page = "";
        });
    }

    // Copies the selected app to its next version.
    function duplicate() {
        if (!idle || app === "") return;
        makeVersion({ "place": parentDir(app), "sub": "" }, parseName(appName).name, ["copy", app], null);
    }

    // The new project joins the list, the selected app stays the same.
    function makeVersion(target, name, source, done) {
        const log = [];
        let folder = newPath(name);
        const read = raw => {
            const line = clean(raw);
            if (line === "") return;
            if (line.startsWith("FOLDER ")) {
                folder = line.slice(7);
                setBuild("creating", { "app": baseName(folder) });
                return;
            }
            log.push(line);
            addLog(line);
        };
        createError = "";
        buildFailed = false;
        // Its own process group, stopped as a whole by the script.
        const args = [target.place, target.sub, name, String(nextVersion(name))].concat(source);
        createJob = plugin.run(["setpriv", "--pdeathsig", "TERM", "--", "setsid"].concat(script("create", args)), {
            "onLine": read,
            "onErrorLine": read,
            "onExit": code => {
                createJob = null;
                if (code === 0) {
                    setBuild("created", { "app": baseName(folder) });
                    if (done) done();
                    // A new folder of versions is searched too.
                    if (folders.indexOf(parentDir(folder)) < 0) addFolder(parentDir(folder));
                    else scan();
                    return;
                }
                if (code === 127) noteFlutter(false);
                setBuild("create_failed", { "app": baseName(folder) });
                createError = code === 127 ? tr("no_program", { "name": "flutter" })
                    : code === 22 ? tr("missing")
                    : log.slice(-3).join("\n") || buildStatus;
                // The form shows the reason, a copy has no form.
                if (page !== "new") plugin.notify(buildStatus, createError);
            }
        });
        setBuild(createJob ? "creating" : "denied", { "app": baseName(folder) });
    }

    function openBuilds() {
        if (allowed && app !== "") Quickshell.execDetached(script("open", [parentDir(app) + "/build"]));
    }

    function measureBuilds() {
        plugin.exec(script("sizes", apps), (code, out) => {
            const sizes = {};
            for (const line of out.split("\n")) {
                const tab = line.indexOf("\t");
                if (tab > 0) sizes[line.slice(tab + 1)] = Number(line.slice(0, tab));
            }
            buildSizes = sizes;
        });
    }

    // The build folder of the app that runs or is being built is in use.
    function canClean(path) {
        return apps.indexOf(path) >= 0 && !(running && path === app) && !(building && path === buildProject);
    }

    // Projects that are not the newest version of their app.
    function oldVersions() {
        return groups.reduce((list, g) => list.concat(g.versions.slice(1).map(v => v.folder)), [])
            .filter(path => canClean(path) && buildSizes[path] > 0);
    }

    function cleanBuilds(paths) {
        const list = paths.filter(canClean);
        if (list.length > 0) plugin.exec(script("clean", list), () => measureBuilds());
    }

    // ---- Shortcut and tab

    // Also takes other names for the keys, and spaces instead of plus signs.
    function normalizeShortcut(text) {
        const names = {
            "WIN": "SUPER", "WINDOWS": "SUPER", "META": "SUPER", "CONTROL": "CTRL", "STRG": "CTRL", "MAJ": "SHIFT",
            "ENTER": "RETURN", "ENTRÉE": "RETURN", "ESPACE": "SPACE", "ESC": "ESCAPE", "ÉCHAP": "ESCAPE", "SUPPR": "DELETE"
        };
        return text.split(/[+\s]+/).filter(key => key !== "").map(key => names[key.toUpperCase()] || key).join(" + ");
    }

    function saveShortcut(keys) {
        recording = false;
        plugin.setSetting("shortcut", keys);
    }

    function openTab() {
        // A panel that changes its size under the pointer would fold: start from a closed one.
        if (!tabShown && plugin.shell.isOpen("quickactions")) plugin.shell.close("quickactions");
        // The first call keeps the panel open, the second one chooses the tab.
        plugin.shell.open("quickactions");
        plugin.shell.open("quickactions", "p:" + plugin.id + "/flutter");
        return "shown";
    }

    function closeTab() {
        if (tabShown) plugin.shell.close("quickactions");
        return "hidden";
    }

    function toggleTab() {
        return tabShown ? closeTab() : openTab();
    }

    function attach(window) {
        if (compositor) compositor.attach(window);
    }

    function setKeymap(layout, variant) {
        if (!compositor || !layout) return;
        compositor.defaultSeat.keymap.layout = layout;
        compositor.defaultSeat.keymap.variant = variant || "";
    }

    function createCompositor() {
        const component = Qt.createComponent("AppCompositor.qml");
        if (component.status !== Component.Ready) {
            plugin.log.error(component.errorString());
            return;
        }
        compositor = component.createObject(Qt.application, { "socketName": socket, "pageSize": Qt.size(pageWidth, pageHeight) });
    }

    // Closes the app of this instance, also when it is still starting.
    function closeOwnApp() {
        Quickshell.execDetached(script("close-apps", [socket, "wait"]));
    }

    onAppShownChanged: if (appShown && statusKey === "no_window") succeed("running")
    onFoldersChanged: {
        // Until a location is chosen, new apps go to the first folder.
        if (folders.length > 0 && plugin.setting("place") === undefined) newPlace = shortPath(folders[0]);
        scan();
    }
    onRunningChanged: if (!running && upgradeWaiting) Qt.callLater(startUpgrade, true)
    onPageChanged: if (page === "builds") measureBuilds()
    onOnlineChanged: if (online && tabShown) checkFlutter()
    onAllowedChanged: {
        if (allowed) scan();
        // Without the permission Flutter is stopped, but not the app it started.
        else if (running) closeOwnApp();
    }
    onPluginChanged: {
        if (!plugin || compositor) return;
        createCompositor();
        newPlace = String(plugin.setting("place", folders.length > 0 ? shortPath(folders[0]) : "~"));
        newInFolder = plugin.setting("inFolder", false) === true;
        const size = plugin.setting("page");
        if (size && size.length === 2) resizePage(size[0], size[1], false);
        scan();
        // The app must use the keyboard layout of the desktop.
        if (canBind) plugin.exec(script("keymap"), (code, out) => {
            const [layout, variant] = out.split("\n").map(value => value.replace("[[EMPTY]]", "").trim());
            setKeymap(layout, variant);
        });
    }

    onUnloading: {
        alive = false;
        if (running) closeOwnApp();
        for (const job of [flutterJob, buildJob, flashJob, createJob]) if (job) job.stop();
        // The renderer of the shell can still hold the last picture of the app:
        // destroying the compositor right now would crash the shell.
        if (compositor) {
            compositor.forgetApp();
            compositor.destroy(6000);
        }
    }

    Loader {
        id: binder
        active: root.canBind
        source: "HyprlandShortcut.qml"
        onLoaded: {
            item.keys = Qt.binding(() => root.shortcut);
            item.plugin = Qt.binding(() => root.plugin);
        }
    }

    Connections {
        target: binder.item
        ignoreUnknownSignals: true
        function onRefused(reason, keys, previous) {
            root.plugin.notify("Flutter", root.tr(reason, { "keys": keys }));
            if (previous !== keys) root.plugin.setSetting("shortcut", previous);
        }
    }

    Timer {
        id: flushTimer
        interval: 100
        onTriggered: root.flushLines()
    }

    // Time for the tab to draw once without the app.
    Timer {
        id: quitDelay
        interval: 150
        onTriggered: root.closeFlutter()
    }

    Timer {
        id: windowTimer
        interval: 15000
        onTriggered: root.checkWindow()
    }

    // Flutter did not close the app in time.
    Timer {
        id: quitTimer
        interval: 3000
        onTriggered: root.forceQuit()
    }

    Ipc {
        function toggle(): string { return root.toggleTab(); }
        function open(): string { return root.openTab(); }
        function close(): string { return root.closeTab(); }
        function showPage(name: string): string {
            root.page = ["folders", "log", "builds", "new"].indexOf(name) >= 0 ? name : "";
            return root.openTab();
        }
        function folders(): string { return root.folders.join("\n"); }
        function pickFolders() { root.pickFolders(); }
        function addFolder(path: string) { root.addFolder(path); }
        function removeFolder(path: string) { root.removeFolder(path); }
        function shortcut(keys: string) { root.saveShortcut(keys); }
        function autostart(on: bool) { root.plugin.setSetting("autostart", on); }
        function start() { root.start(); }
        function stop() { root.stop(); }
        function reload() { root.reload(); }
        function restart() { root.restart(); }
        function build() { root.build(); }
        function cancelBuild() { root.cancelBuild(); }
        function flash() { root.flash(); }
        function create(name: string, org: string) { root.createApp(name, org || root.organization); }
        function duplicate() { root.duplicate(); }
        function openBuilds() { root.openBuilds(); }
        function upgradeFlutter() { root.upgradeFlutter(); }
        function log(): string {
            root.flushLines();
            return root.logLines.join("\n");
        }
        function apps(): string { return root.apps.join("\n"); }
        function select(name: string) { root.selectApp(root.apps.find(path => path === name || root.baseName(path) === name) || ""); }
        function size(width: int, height: int) { root.resizePage(width, height, true); }
        function status(): string {
            return root.appName + " : " + root.status + ", " + root.pageWidth + "x" + root.pageHeight + (root.buildStatus !== "" ? ", " + root.buildStatus : "");
        }
    }
}
