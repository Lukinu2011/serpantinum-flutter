import QtQuick
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell

// The small Wayland compositor that receives the window of the app.
WaylandCompositor {
    id: root

    property size pageSize: Qt.size(400, 700)
    property var toplevel: null
    property var shellSurface: null

    // Full screen removes the title bar and the shadows of GTK.
    function applySize() {
        if (toplevel) toplevel.sendFullscreen(pageSize);
    }

    function forgetApp() {
        toplevel = null;
        shellSurface = null;
    }

    // The output belongs to the compositor, which destroys it.
    function attach(window) {
        if (window && !outputFor(window)) outputComponent.createObject(root, { "compositor": root, "window": window });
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
            root.toplevel = toplevel;
            root.shellSurface = xdgSurface;
            root.applySize();
        }
    }
}
