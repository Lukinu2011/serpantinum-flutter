import QtQuick
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell

// The small Wayland compositor that receives the window of the app.
WaylandCompositor {
    id: root

    property size pageSize: Qt.size(400, 700)
    // Windows of the app, the newest last: a dialog gives its place back when it closes.
    property var windows: []
    readonly property var current: windows.length > 0 ? windows[windows.length - 1] : null
    readonly property var shellSurface: current ? current.xdgSurface : null
    // True once the app has drawn something in its window.
    readonly property bool shown: shellSurface !== null && shellSurface.surface !== null && shellSurface.surface.hasContent
    // GTK cannot open a window without a screen, which comes with the first tab.
    property bool hasOutput: false

    // Full screen removes the title bar and the shadows of GTK.
    function applySize() {
        for (const window of windows) window.toplevel.sendFullscreen(pageSize);
    }

    function forgetApp() {
        windows = [];
    }

    // The output belongs to the compositor, which destroys it.
    function attach(window) {
        if (window && !outputFor(window)) outputComponent.createObject(root, { "compositor": root, "window": window });
        if (window) hasOutput = true;
    }

    onPageSizeChanged: sizeTimer.start()

    // Groups the quick changes while the corner is dragged.
    Timer {
        id: sizeTimer
        interval: 30
        onTriggered: root.applySize()
    }

    Component {
        id: outputComponent
        WaylandOutput { sizeFollowsWindow: false }
    }

    XdgShell {
        onToplevelCreated: (toplevel, xdgSurface) => {
            const window = { "toplevel": toplevel, "xdgSurface": xdgSurface };
            const forget = () => { root.windows = root.windows.filter(other => other !== window); };
            toplevel.Component.destruction.connect(forget);
            xdgSurface.surface.surfaceDestroyed.connect(forget);
            root.windows = root.windows.concat([window]);
            root.applySize();
        }
    }
}
