import QtQuick
import QtWayland.Compositor
import qs.sdk

QuickActionTab {
    id: root

    readonly property var main: plugin ? plugin.main : null
    readonly property string edge: parent && parent.activeEdge ? parent.activeEdge : "left"
    readonly property bool sideways: edge === "top" || edge === "bottom"
    readonly property var hostWindow: root.Window.window

    readonly property real pageWidth: main ? main.pageWidth : 400
    readonly property real pageHeight: main ? main.pageHeight : 700
    readonly property real gap: s(6)
    readonly property real chrome: bar.height + gap * 3
    // A page larger than the screen is shown smaller, its real size stays the same.
    readonly property real zoom: {
        const width = hostWindow ? hostWindow.width : 1920;
        const height = hostWindow ? hostWindow.height : 1080;
        return Math.min(1, (width * 0.85 - gap * 2) / pageWidth, (height * 0.88 - chrome) / pageHeight);
    }
    // Length of the panel without extra room, known only by the shell.
    property real baseLength: s(300)

    // Read by the quick actions panel.
    property int requestedLayoutTemplate: 1
    property real preferredWidth: Math.max(s(412), pageWidth * zoom + gap * 2 + s(4))
    property real preferredExtraLength: Math.max(0, pageHeight * zoom + chrome - baseLength)
    readonly property bool hasHoveredPopup: grip.pressed || appList.popupHovered || versionList.popupHovered || presetList.popupHovered

    readonly property var presets: [
        { "name": tr("small_phone"), "size": [360, 640] },
        { "name": tr("phone"), "size": [400, 700] },
        { "name": tr("large_phone"), "size": [430, 932] },
        { "name": tr("tablet"), "size": [800, 1280] },
        { "name": tr("computer"), "size": [1280, 720] }
    ]

    function tr(key, args) {
        return main ? main.tr(key, args) : "";
    }

    function s(value) {
        return plugin ? plugin.s(value) : value;
    }

    function unfocusInputs() {
        root.forceActiveFocus();
    }

    function attach() {
        if (main && hostWindow) main.attach(hostWindow);
    }

    function begin() {
        if (!active || !main) return;
        main.scan();
        main.checkFlutter();
        // Nothing to run without a folder: show where to add one.
        if (main.folders.length === 0) main.page = "folders";
        main.autoStart();
    }

    function syncLists() {
        const group = main ? main.group : null;
        appList.currentIndex = group ? main.groups.indexOf(group) : -1;
        versionList.currentIndex = group ? group.versions.findIndex(v => v.folder === main.app) : -1;
    }

    // Name of the key for Hyprland, empty if it is not supported.
    function keyName(key) {
        if ((key >= Qt.Key_A && key <= Qt.Key_Z) || (key >= Qt.Key_0 && key <= Qt.Key_9)) return String.fromCharCode(key);
        if (key >= Qt.Key_F1 && key <= Qt.Key_F24) return "F" + (key - Qt.Key_F1 + 1);
        const names = {};
        names[Qt.Key_Space] = "SPACE";
        names[Qt.Key_Return] = "RETURN";
        names[Qt.Key_Tab] = "TAB";
        names[Qt.Key_Backspace] = "BACKSPACE";
        names[Qt.Key_Delete] = "DELETE";
        names[Qt.Key_Insert] = "INSERT";
        names[Qt.Key_Home] = "HOME";
        names[Qt.Key_End] = "END";
        names[Qt.Key_PageUp] = "PRIOR";
        names[Qt.Key_PageDown] = "NEXT";
        names[Qt.Key_Left] = "LEFT";
        names[Qt.Key_Right] = "RIGHT";
        names[Qt.Key_Up] = "UP";
        names[Qt.Key_Down] = "DOWN";
        return names[key] || "";
    }

    function showPage(name) {
        main.page = main.page === name ? "" : name;
    }

    function sizeText(kib) {
        return kib >= 1048576 ? (kib / 1048576).toFixed(1) + " GB" : Math.max(1, Math.round(kib / 1024)) + " MB";
    }

    function measure() {
        const host = parent;
        if (!host || host.modWidth === undefined) return;
        if (sideways) baseLength = host.modWidth - host.itemExt - s(4);
        else if (host.restLength > 0) baseLength = host.restLength - host.modExt;
    }

    onActiveChanged: {
        if (main) main.noteTab(root, active);
        begin();
    }
    Component.onDestruction: if (main) main.noteTab(root, false)
    onHostWindowChanged: attach()
    onSidewaysChanged: Qt.callLater(measure)
    onMainChanged: {
        if (main) main.noteTab(root, active);
        attach();
        syncLists();
        begin();
    }
    Component.onCompleted: {
        attach();
        syncLists();
        Qt.callLater(measure);
        begin();
    }

    Connections {
        target: root.parent
        ignoreUnknownSignals: true
        function onRestLengthChanged() { Qt.callLater(root.measure); }
    }

    Connections {
        target: root.main
        function onScannedChanged() { root.begin(); }
        function onGroupChanged() { root.syncLists(); }
        function onAppChanged() { root.syncLists(); }
    }

    Column {
        id: bar
        z: 10
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: root.gap }
        spacing: root.s(4)

        Item {
            z: 2
            width: parent.width
            height: appList.height

            PluginDropdown {
                id: appList
                z: 2
                width: root.s(170)
                options: root.main ? root.main.groups.map(g => g.name) : []
                boundsItem: root
                onValueChanged: (index, value) => root.main.selectGroup(value)
            }

            // Shown only if the app has several versions.
            PluginDropdown {
                id: versionList
                z: 2
                anchors { left: appList.right; leftMargin: root.s(4) }
                visible: options.length > 1
                width: visible ? root.s(100) : 0
                options: root.main && root.main.group ? root.main.group.versions.map(v => v.label) : []
                boundsItem: root
                onValueChanged: (index, value) => root.main.selectVersion(value)
            }

            PluginText {
                anchors { left: versionList.right; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: root.s(8) }
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.main ? root.main.status : ""
                color: root.main && root.main.failed ? root.plugin.theme.red : root.plugin.theme.text
            }
        }

        // Wraps if the texts of the language are too long.
        Flow {
            width: parent.width
            spacing: root.s(4)

            PluginButton {
                text: root.tr("reload")
                enabled: root.main !== null && root.main.ready
                opacity: enabled ? 1 : 0.4
                onClicked: root.main.reload()
            }
            PluginButton {
                text: root.tr("restart")
                enabled: root.main !== null && root.main.ready
                opacity: enabled ? 1 : 0.4
                onClicked: root.main.restart()
            }
            PluginButton {
                text: root.main && root.main.running ? root.tr("stop") : root.tr("start")
                enabled: root.main !== null && !root.main.upgrading
                opacity: enabled ? 1 : 0.4
                onClicked: root.main.running ? root.main.stop() : root.main.start()
            }
            PluginIconButton {
                accentColor: root.plugin.theme.surface1
                icon: root.main && root.main.page === "log" ? "󰅖" : "󰆍"
                onClicked: root.showPage("log")
            }
            PluginIconButton {
                accentColor: root.plugin.theme.surface1
                icon: root.main && root.main.page === "folders" ? "󰅖" : "󰉋"
                onClicked: root.showPage("folders")
            }
            PluginIconButton {
                accentColor: root.plugin.theme.surface1
                icon: root.main && root.main.page === "new" ? "󰅖" : "󰐕"
                onClicked: root.showPage("new")
            }
        }

        Flow {
            width: parent.width
            spacing: root.s(4)

            PluginButton {
                text: root.main && root.main.building ? root.tr("cancel") : root.tr("build_apk")
                enabled: root.main !== null && !root.main.flashing && !root.main.upgrading
                opacity: enabled ? 1 : 0.4
                onClicked: root.main.building ? root.main.cancelBuild() : root.main.build()
            }
            PluginButton {
                text: root.tr("flash")
                enabled: root.main !== null && !root.main.building && !root.main.flashing && !root.main.upgrading
                opacity: enabled ? 1 : 0.4
                onClicked: root.main.flash()
            }
            PluginIconButton {
                accentColor: root.plugin.theme.surface1
                icon: "󰝰"
                onClicked: root.main.openBuilds()
            }
            PluginIconButton {
                accentColor: root.plugin.theme.surface1
                icon: root.main && root.main.page === "builds" ? "󰅖" : "󰃢"
                onClicked: root.showPage("builds")
            }
            PluginIconButton {
                accentColor: root.plugin.theme.surface1
                icon: "󰆏"
                enabled: root.main !== null && root.main.idle && root.main.app !== ""
                opacity: enabled ? 1 : 0.4
                onClicked: root.main.duplicate()
            }
        }

        Row {
            z: 1
            spacing: root.s(4)

            PluginDropdown {
                id: presetList
                width: root.s(130)
                options: root.presets.map(preset => preset.name)
                placeholderText: root.tr("custom")
                boundsItem: root
                currentIndex: root.presets.findIndex(preset => preset.size[0] === root.pageWidth && preset.size[1] === root.pageHeight)
                onValueChanged: index => {
                    const size = root.presets[index].size;
                    root.main.resizePage(size[0], size[1], true);
                    currentIndex = Qt.binding(() => root.presets.findIndex(preset => preset.size[0] === root.pageWidth && preset.size[1] === root.pageHeight));
                }
            }
            PluginNumber {
                id: widthBox
                width: root.s(112)
                from: 200
                to: 3840
                stepSize: 10
                Binding on value { value: root.pageWidth; when: !widthBox.isEditing }
                onTriggered: root.main.resizePage(value, root.pageHeight, true)
            }
            PluginNumber {
                id: heightBox
                width: root.s(112)
                from: 200
                to: 2160
                stepSize: 10
                Binding on value { value: root.pageHeight; when: !heightBox.isEditing }
                onTriggered: root.main.resizePage(root.pageWidth, value, true)
            }
            PluginIconButton {
                accentColor: root.plugin.theme.surface1
                icon: "󰑵"
                onClicked: root.main.resizePage(root.pageHeight, root.pageWidth, true)
            }
        }

        // Shown only if there is a new version of Flutter.
        PluginButton {
            visible: root.main !== null && root.main.online && root.main.newFlutter !== "" && !root.main.upgrading
            text: root.main ? root.tr("update_flutter", { "version": root.main.newFlutter }) : ""
            enabled: root.main !== null && root.main.idle
            opacity: enabled ? 1 : 0.4
            onClicked: root.main.upgradeFlutter()
        }

        PluginText {
            visible: text !== ""
            width: parent.width
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
            text: root.main ? root.main.buildStatus : ""
            color: root.main && root.main.buildFailed ? root.plugin.theme.red : root.plugin.theme.subtext0
        }
    }

    Item {
        id: area
        anchors { top: bar.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: root.gap }
        clip: true

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.pageWidth * root.zoom
            height: root.pageHeight * root.zoom

            Item {
                width: root.pageWidth
                height: root.pageHeight
                scale: root.zoom
                transformOrigin: Item.TopLeft

                // Unloaded before the compositor is destroyed: the shell would crash
                // if the pointer was still over the app.
                Loader {
                    active: root.main !== null && root.main.alive
                    // Hidden behind another page, the app must not take the keyboard.
                    // Closed with the panel, it must let go of the pointer before it is destroyed.
                    enabled: root.active && root.main !== null && root.main.page === "" && !root.main.detached
                    // An item that is not drawn would keep the last picture of a closed app.
                    visible: root.main !== null && (root.main.page === "" || root.main.detached)
                    sourceComponent: ShellSurfaceItem {
                        // Tells the panel that this item takes the keyboard, like a text field.
                        readonly property int cursorPosition: 0
                        shellSurface: root.main ? root.main.shellSurface : null
                        autoCreatePopupItems: true
                        smooth: true
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: root.main !== null && (root.main.buildFailed || !root.main.appShown)
            color: root.plugin ? root.plugin.theme.base : "transparent"
            radius: root.plugin ? root.plugin.theme.borderRadius : 0

            PluginText {
                anchors { fill: parent; margins: root.s(10) }
                verticalAlignment: Text.AlignBottom
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                clip: true
                font.family: "monospace"
                font.pixelSize: root.s(11)
                text: root.main ? root.main.lines.slice(-20).join("\n") : ""
            }

            MouseArea {
                anchors.fill: parent
                // A click closes the messages of a failed build and shows the app again.
                onClicked: root.main.buildFailed = false
            }
        }

        // Nothing works without Flutter: say how to get it.
        Rectangle {
            anchors.fill: parent
            visible: root.main !== null && root.main.flutterMissing && !root.main.running && root.main.page === ""
            color: root.plugin ? root.plugin.theme.base : "transparent"
            radius: root.plugin ? root.plugin.theme.borderRadius : 0

            Column {
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: root.s(16) }
                spacing: root.s(10)

                PluginText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.bold: true
                    text: root.tr("flutter_missing")
                }
                PluginText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: root.plugin ? root.plugin.theme.subtext0 : "white"
                    text: root.tr("flutter_missing_text")
                }
                PluginButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.tr("install_guide")
                    onClicked: {
                        Qt.openUrlExternally("https://docs.flutter.dev/get-started");
                        root.main.closeTab();
                    }
                }
                PluginButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.tr("retry")
                    onClicked: root.main.scan()
                }
            }
        }

        // Messages of Flutter, the app and the builds.
        Rectangle {
            anchors.fill: parent
            visible: root.main !== null && root.main.page === "log"
            color: root.plugin ? root.plugin.theme.base : "transparent"
            radius: root.plugin ? root.plugin.theme.borderRadius : 0

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                onWheel: wheel => wheel.accepted = true
            }

            Item {
                id: logHead
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: root.s(10) }
                height: copyLog.height

                PluginText {
                    anchors { left: parent.left; right: copyLog.left; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    font.bold: true
                    text: root.tr("log")
                }
                PluginButton {
                    id: copyLog
                    anchors { right: clearLog.left; rightMargin: root.s(4) }
                    // Shows a check mark for a moment once the messages are copied, at the same width.
                    property real copiedWidth: 0
                    width: copiedTimer.running ? copiedWidth : implicitWidth
                    text: copiedTimer.running ? "" : root.tr("copy")
                    icon: copiedTimer.running ? "󰄬" : ""
                    visible: root.plugin !== null && root.plugin.clipboard !== null
                    onClicked: {
                        root.plugin.clipboard.copy(root.main.logLines.join("\n"));
                        copiedWidth = width;
                        copiedTimer.restart();
                    }

                    Timer {
                        id: copiedTimer
                        interval: 2000
                    }
                }
                PluginButton {
                    id: clearLog
                    anchors.right: parent.right
                    text: root.tr("clear")
                    onClicked: {
                        root.main.flushLines();
                        root.main.logLines = [];
                    }
                }
            }

            PluginText {
                anchors.centerIn: parent
                visible: root.main !== null && root.main.logLines.length === 0
                text: root.tr("no_log")
                color: root.plugin ? root.plugin.theme.subtext0 : "white"
            }

            Flickable {
                id: logView
                // Follows the new messages until the user scrolls up.
                property bool follow: true
                anchors { top: logHead.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: root.s(10) }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentHeight: logText.height
                onMovementEnded: follow = atYEnd
                onContentHeightChanged: if (follow) contentY = Math.max(0, contentHeight - height)
                onHeightChanged: if (follow) contentY = Math.max(0, contentHeight - height)

                PluginText {
                    id: logText
                    width: logView.width
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    font.family: "monospace"
                    font.pixelSize: root.s(11)
                    text: root.main && root.main.page === "log" ? root.main.logLines.join("\n") : ""
                }
            }
        }

        // Space used by the build folders, cleaned in two clicks.
        Rectangle {
            id: buildsPage
            // What the next click deletes: a path, "old", or nothing.
            property string pending: ""
            readonly property var projects: root.main ? root.main.apps.filter(path => root.main.buildSizes[path] > 0) : []

            function ask(what) {
                if (pending !== what) {
                    pending = what;
                    pendingTimer.restart();
                    return;
                }
                pending = "";
                root.main.cleanBuilds(what === "old" ? root.main.oldVersions() : [what]);
            }

            anchors.fill: parent
            visible: root.main !== null && root.main.page === "builds"
            onVisibleChanged: pending = ""
            color: root.plugin ? root.plugin.theme.base : "transparent"
            radius: root.plugin ? root.plugin.theme.borderRadius : 0

            Timer {
                id: pendingTimer
                interval: 4000
                onTriggered: buildsPage.pending = ""
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                onWheel: wheel => wheel.accepted = true
            }

            Column {
                id: buildsHead
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: root.s(10) }
                spacing: root.s(8)

                PluginText {
                    width: parent.width
                    elide: Text.ElideRight
                    font.bold: true
                    text: buildsPage.projects.length === 0 ? root.tr("no_builds")
                        : root.tr("builds") + " (" + root.sizeText(buildsPage.projects.reduce((sum, path) => sum + root.main.buildSizes[path], 0)) + ")"
                }
                PluginButton {
                    readonly property var old: root.main && buildsPage.visible ? root.main.oldVersions() : []
                    visible: old.length > 0
                    text: (buildsPage.pending === "old" ? root.tr("confirm") : root.tr("clean_old"))
                        + " (" + root.sizeText(old.reduce((sum, path) => sum + root.main.buildSizes[path], 0)) + ")"
                    onClicked: buildsPage.ask("old")
                }
            }

            ListView {
                anchors { top: buildsHead.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: root.s(10) }
                clip: true
                spacing: root.s(6)
                boundsBehavior: Flickable.StopAtBounds
                model: buildsPage.projects

                delegate: PluginCard {
                    id: buildRow
                    required property string modelData

                    width: ListView.view.width
                    height: root.s(48)

                    Column {
                        anchors { left: parent.left; right: cleanOne.left; verticalCenter: parent.verticalCenter; margins: root.s(10) }
                        spacing: root.s(2)

                        PluginText {
                            width: parent.width
                            elide: Text.ElideMiddle
                            textFormat: Text.PlainText
                            text: root.main.baseName(buildRow.modelData)
                        }
                        PluginText {
                            font.pixelSize: root.s(10)
                            text: root.sizeText(root.main.buildSizes[buildRow.modelData] || 0)
                            color: root.plugin.theme.subtext0
                        }
                    }
                    PluginButton {
                        id: cleanOne
                        anchors { right: parent.right; rightMargin: root.s(8); verticalCenter: parent.verticalCenter }
                        enabled: root.main.canClean(buildRow.modelData)
                        opacity: enabled ? 1 : 0.4
                        text: buildsPage.pending === buildRow.modelData ? root.tr("confirm") : root.tr("clear")
                        onClicked: buildsPage.ask(buildRow.modelData)
                    }
                }
            }
        }

        // Form of a new project.
        Rectangle {
            id: newPage
            readonly property string name: root.main ? root.main.newName.trim() : ""
            readonly property string org: orgInput.text.trim()
            readonly property bool nameOk: root.main !== null && root.main.validName(name)
            readonly property bool orgOk: root.main !== null && root.main.validOrganization(org)
            // Another version of an app goes next to the other ones.
            readonly property bool known: root.main !== null && root.main.groups.some(g => g.name === name)

            function create() {
                if (root.main.canCreate(name, org)) root.unfocusInputs();
                root.main.createApp(name, org);
            }

            // The fields are filled again after the choice of a folder, which closes the panel.
            function fill() {
                if (!root.main) return;
                if (nameInput.text !== root.main.newName) nameInput.text = root.main.newName;
                if (placeInput.text !== root.main.newPlace) placeInput.text = root.main.newPlace;
            }

            anchors.fill: parent
            visible: root.main !== null && root.main.page === "new"
            color: root.plugin ? root.plugin.theme.base : "transparent"
            radius: root.plugin ? root.plugin.theme.borderRadius : 0
            onVisibleChanged: {
                if (!visible) return;
                fill();
                orgInput.text = root.main.organization;
                root.main.createError = "";
            }
            onNameChanged: if (root.main) root.main.createError = ""
            // Already visible when the tab opens on this page: onVisibleChanged is not called.
            Component.onCompleted: {
                fill();
                if (root.main) orgInput.text = root.main.organization;
            }

            Connections {
                target: root.main
                function onNewNameChanged() { newPage.fill(); }
                function onNewPlaceChanged() { newPage.fill(); }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                onClicked: root.unfocusInputs()
                onWheel: wheel => wheel.accepted = true
            }

            Column {
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: root.s(10) }
                spacing: root.s(8)

                PluginText {
                    text: root.tr("new_app")
                    font.bold: true
                }
                Column {
                    width: parent.width
                    spacing: root.s(8)

                    PluginInput {
                        id: nameInput
                        width: parent.width
                        placeholderText: root.tr("app_name")
                        onTextChanged: if (root.main) root.main.newName = text
                        onAccepted: newPage.create()
                    }
                    PluginText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: root.s(10)
                        color: !root.plugin ? "white" : newPage.name !== "" && !newPage.nameOk ? root.plugin.theme.red : root.plugin.theme.subtext0
                        text: root.tr("app_name_help")
                    }
                    PluginInput {
                        id: orgInput
                        width: parent.width
                        placeholderText: root.tr("org")
                        onAccepted: newPage.create()
                    }
                    PluginText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: root.s(10)
                        color: !root.plugin ? "white" : newPage.org !== "" && !newPage.orgOk ? root.plugin.theme.red : root.plugin.theme.subtext0
                        text: root.tr("org_help")
                    }
                    Item {
                        visible: !newPage.known
                        width: parent.width
                        height: placeButton.height

                        PluginInput {
                            id: placeInput
                            anchors { left: parent.left; right: placeButton.left; rightMargin: root.s(4) }
                            height: placeButton.height
                            placeholderText: root.tr("place")
                            onTextChanged: if (root.main) root.main.newPlace = text
                            onAccepted: newPage.create()
                        }
                        PluginButton {
                            id: placeButton
                            anchors.right: parent.right
                            text: root.tr("browse")
                            onClicked: root.main.pickPlace()
                        }
                    }
                    Item {
                        visible: !newPage.known
                        width: parent.width
                        height: Math.max(inFolderText.height, inFolder.height)

                        PluginText {
                            id: inFolderText
                            anchors { left: parent.left; right: inFolder.left; rightMargin: root.s(8); verticalCenter: parent.verticalCenter }
                            wrapMode: Text.Wrap
                            text: root.tr("in_folder")
                        }
                        PluginSwitch {
                            id: inFolder
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            Binding on checked { value: root.main !== null && root.main.newInFolder }
                            onToggled: value => root.main.newInFolder = value
                        }
                    }
                    PluginText {
                        visible: newPage.known
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: root.tr("version_exists")
                    }
                    PluginText {
                        width: parent.width
                        elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                        visible: newPage.nameOk
                        color: root.plugin ? root.plugin.theme.subtext0 : "white"
                        text: visible ? root.main.shortPath(root.main.newPath(newPage.name)) : ""
                    }
                    PluginButton {
                        text: root.main && root.main.creating ? root.tr("creating", { "app": newPage.name }) : root.tr("create")
                        enabled: root.main !== null && root.main.canCreate(newPage.name, newPage.org)
                        opacity: enabled ? 1 : 0.4
                        onClicked: newPage.create()
                    }
                    PluginText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        visible: text !== ""
                        color: root.plugin ? root.plugin.theme.red : "white"
                        text: root.main ? root.main.createError : ""
                    }
                }
            }
        }

        // Folders to search for apps.
        Rectangle {
            anchors.fill: parent
            visible: root.main !== null && root.main.page === "folders"
            color: root.plugin ? root.plugin.theme.base : "transparent"
            radius: root.plugin ? root.plugin.theme.borderRadius : 0

            // Keeps the pointer away from the app behind.
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.AllButtons
                onClicked: root.unfocusInputs()
                onWheel: wheel => wheel.accepted = true
            }

            Column {
                id: folderForm
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: root.s(10) }
                spacing: root.s(8)

                PluginText {
                    text: root.tr("set_folders")
                    font.bold: true
                }
                Item {
                    width: parent.width
                    height: addButton.height

                    PluginInput {
                        id: folderInput
                        anchors { left: parent.left; right: addButton.left; rightMargin: root.s(4) }
                        height: addButton.height
                        placeholderText: "~/Projects"
                        onAccepted: addButton.add()
                    }
                    PluginButton {
                        id: addButton
                        anchors.right: parent.right
                        text: root.tr("add")
                        function add() {
                            root.main.addFolder(folderInput.text);
                            folderInput.text = "";
                        }
                        onClicked: add()
                    }
                }
                PluginButton {
                    text: root.tr("browse")
                    onClicked: root.main.pickFolders()
                }
            }

            // Keyboard shortcut: one click, then the keys.
            Item {
                id: shortcutRow
                visible: root.main !== null && root.main.canBind
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: root.s(10) }
                height: clearShortcut.height

                PluginText {
                    anchors { left: parent.left; right: recordButton.left; rightMargin: root.s(8); verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: root.tr("set_shortcut")
                }
                PluginButton {
                    id: recordButton
                    anchors { right: clearShortcut.left; rightMargin: root.s(4); verticalCenter: parent.verticalCenter }
                    text: !root.main ? "" : root.main.recording ? root.tr("press_keys") : root.main.shortcut || "—"
                    onClicked: root.main.recording = !root.main.recording
                }
                PluginIconButton {
                    id: clearShortcut
                    anchors.right: parent.right
                    icon: "󰅖"
                    onClicked: root.main.saveShortcut("")
                }
                Item {
                    id: recorder
                    // Tells the panel that this item takes the keyboard, like a text field.
                    readonly property int cursorPosition: 0
                    readonly property bool wanted: root.active && root.main !== null && root.main.recording
                    onWantedChanged: if (wanted) Qt.callLater(forceActiveFocus)
                    Component.onCompleted: if (wanted) Qt.callLater(forceActiveFocus)
                    onActiveFocusChanged: if (!activeFocus && root.main) root.main.recording = false
                    Keys.onShortcutOverride: event => event.accepted = true
                    Keys.onPressed: event => {
                        event.accepted = true;
                        if (event.key === Qt.Key_Escape) {
                            root.unfocusInputs();
                            return;
                        }
                        const name = root.keyName(event.key);
                        const mods = [];
                        if (event.modifiers & Qt.MetaModifier) mods.push("SUPER");
                        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL");
                        if (event.modifiers & Qt.AltModifier) mods.push("ALT");
                        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT");
                        // Without Super, Ctrl or Alt, the shortcut would get in the way of typing.
                        const free = /^F\d+$/.test(name) || mods.some(mod => mod !== "SHIFT");
                        if (name === "" || !free) return;
                        root.main.saveShortcut(mods.concat([name]).join(" + "));
                        root.unfocusInputs();
                    }
                }
            }

            ListView {
                anchors { top: folderForm.bottom; left: parent.left; right: parent.right; bottom: shortcutRow.top; margins: root.s(10) }
                clip: true
                spacing: root.s(6)
                boundsBehavior: Flickable.StopAtBounds
                model: root.main ? root.main.folders : []

                delegate: PluginCard {
                    id: row
                    required property string modelData
                    readonly property bool lost: root.main.missing.indexOf(modelData) >= 0
                    readonly property int count: root.main.apps.filter(path => root.main.parentDir(path) === modelData).length

                    width: ListView.view.width
                    height: root.s(48)

                    Column {
                        anchors { left: parent.left; right: removeButton.left; verticalCenter: parent.verticalCenter; margins: root.s(10) }
                        spacing: root.s(2)

                        PluginText {
                            width: parent.width
                            elide: Text.ElideMiddle
                            textFormat: Text.PlainText
                            text: root.main.shortPath(row.modelData)
                        }
                        PluginText {
                            font.pixelSize: root.s(10)
                            text: row.lost ? root.tr("missing") : row.count === 0 ? root.tr("no_project") : root.tr("projects", { "n": row.count })
                            color: row.lost ? root.plugin.theme.red : root.plugin.theme.subtext0
                        }
                    }
                    PluginIconButton {
                        id: removeButton
                        accentColor: root.plugin.theme.surface1
                        anchors { right: parent.right; rightMargin: root.s(8); verticalCenter: parent.verticalCenter }
                        icon: "󰅖"
                        onClicked: root.main.removeFolder(row.modelData)
                    }
                }
            }
        }
    }

    // Corner to drag to change the size, double click to reset it.
    MouseArea {
        id: grip

        property point from
        property real fromWidth: 0
        property real fromHeight: 0
        property real fromZoom: 1
        readonly property bool onLeft: root.edge === "right"
        readonly property bool onTop: root.edge === "bottom"

        z: 5
        x: onLeft ? 0 : root.width - width
        y: onTop ? 0 : root.height - height
        width: root.s(18)
        height: width
        hoverEnabled: true
        preventStealing: true
        cursorShape: onLeft !== onTop ? Qt.SizeBDiagCursor : Qt.SizeFDiagCursor

        onPressed: mouse => {
            from = mapToItem(null, mouse.x, mouse.y);
            fromWidth = root.pageWidth;
            fromHeight = root.pageHeight;
            fromZoom = root.zoom;
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            const at = mapToItem(null, mouse.x, mouse.y);
            // The panel is centered on its edge: it grows on both sides.
            const dx = (at.x - from.x) * (onLeft ? -1 : 1) * (root.sideways ? 2 : 1);
            const dy = (at.y - from.y) * (onTop ? -1 : 1) * (root.sideways ? 1 : 2);
            root.main.resizePage(fromWidth + dx / fromZoom, fromHeight + dy / fromZoom, false);
        }
        onReleased: root.main.resizePage(root.pageWidth, root.pageHeight, true)
        onDoubleClicked: root.main.resizePage(400, 700, true)

        Rectangle {
            anchors.centerIn: parent
            width: root.s(8)
            height: width
            radius: width / 2
            color: root.plugin ? root.plugin.theme.mauve : "white"
            opacity: grip.containsMouse || grip.pressed ? 1 : 0.5
        }
    }
}
