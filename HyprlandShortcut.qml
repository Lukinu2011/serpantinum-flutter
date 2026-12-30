import QtQuick
import Quickshell
import Quickshell.Hyprland

// Keeps the keyboard shortcut in the running Hyprland, without changing its files.
Item {
    id: root

    property var plugin: null
    property string keys: ""
    // The last shortcut that worked, put back if the next one is refused.
    property string lastKeys: ""
    property bool busy: false
    property bool again: false

    readonly property string instanceId: String(Date.now()) + Math.floor(Math.random() * 1e6)
    readonly property string removeLua: "if _G.lukinu_flutter then pcall(function() _G.lukinu_flutter.bind:remove() end) _G.lukinu_flutter = nil end"

    // reason: "shortcut_taken" or "shortcut_invalid"
    signal refused(string reason, string keys, string previous)

    function apply() {
        if (!plugin || !plugin.permissions.has("exec")) return;
        if (busy) {
            again = true;
            return;
        }
        const wanted = keys;
        // This text goes into Lua code: only names of keys are let through.
        if (!/^[\w+: ]*$/.test(wanted)) {
            refused("shortcut_invalid", wanted, lastKeys);
            return;
        }
        const add = wanted === "" ? "" : `_G.lukinu_flutter = { id = "${instanceId}", bind = hl.bind("${wanted}", `
            + `hl.dsp.exec_cmd("serpantinum plugin ipc lukinu.flutter toggle"), { description = "Flutter (lukinu.flutter)" }) }`;
        busy = plugin.exec(["sh", plugin.path + "/scripts/bind.sh", removeLua, add], code => {
            busy = false;
            if (again) {
                again = false;
                apply();
            } else if (code === 0) {
                lastKeys = wanted;
            } else if (code === 3 || code === 4) {
                refused(code === 3 ? "shortcut_taken" : "shortcut_invalid", wanted, lastKeys);
            }
        });
    }

    onKeysChanged: delay.restart()
    onPluginChanged: delay.restart()

    // Waits for the end of the typing in the settings.
    Timer {
        id: delay
        interval: 800
        onTriggered: root.apply()
    }

    // Hyprland drops such shortcuts when it reads its configuration again.
    Connections {
        target: Hyprland
        function onRawEvent(event) { if (event.name === "configreloaded") delay.restart(); }
    }

    // Removes only its own shortcut: a reloaded plugin may have added a new one already.
    Component.onDestruction: {
        // While busy, a first shortcut may be on its way without being in lastKeys yet.
        if ((lastKeys === "" && !busy) || !plugin || !plugin.permissions.has("exec")) return;
        Quickshell.execDetached(["hyprctl", "eval",
            `if _G.lukinu_flutter and _G.lukinu_flutter.id == "${instanceId}" then ${removeLua} end`]);
    }
}
