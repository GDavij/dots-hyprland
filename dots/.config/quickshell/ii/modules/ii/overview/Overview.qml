import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import Qt.labs.synchronizer
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland

Scope {
    id: overviewScope
    property bool dontAutoCancelSearch: false

    PanelWindow {
        id: panelWindow
        property string searchingText: ""
        readonly property HyprlandMonitor monitor: Hyprland.monitorFor(panelWindow.screen)
        property bool monitorIsFocused: (Hyprland.focusedMonitor?.id == monitor?.id)
        // Stays mapped until the cloth is folded away; tying this to the animation unmapped it for a moment
        property bool shown: false
        visible: shown
        exclusiveZone: 0

        // Cloth movement
        readonly property bool searching: searchingText !== ""
        readonly property var prefixes: [Config.options.search.prefix.action, Config.options.search.prefix.clipboard, Config.options.search.prefix.emojis, Config.options.search.prefix.math, Config.options.search.prefix.shellCommand, Config.options.search.prefix.webSearch]
        readonly property var apps: AppSearch.fuzzyQuery(StringUtils.cleanOnePrefix(searchingText, [Config.options.search.prefix.app]))
        // Typing filters the grid. The result list appears only for clipboard, emoji, sums and the like, or when no app matches
        readonly property bool listing: searching && (prefixes.some(p => searchingText.startsWith(p)) || apps.length === 0)
        readonly property bool moving: openAnim.running || closeAnim.running
        readonly property string shaderPath: "file://" + Quickshell.shellPath("modules/ii/dock/shaders")
        readonly property real dockSpace: Config.options.dock.enable && !Config.options.dock.pinnedOnStartup ? Config.options.dock.height + Appearance.sizes.hyprlandGapsOut : 0
        property real unroll: 0
        property real sway: 1
        property real phase: 0

        function launch(entry, item) {
            if (!entry)
                return;
            if (Config.options.dock.enable) { // The icon flies to the dock and floats there until the app opens
                TaskbarApps.markLaunching(entry.id);
                if (item) {
                    const p = item.mapToItem(null, item.width / 2, 34);
                    const reserved = Config.options.dock.pinnedOnStartup ? Config.options.dock.height + Appearance.sizes.hyprlandGapsOut : 0;
                    TaskbarApps.flightRequested(entry.id, Quickshell.iconPath(entry.icon, "application-x-executable"), panelWindow.screen.name, p.x, panelWindow.screen.height - reserved - panelWindow.height + p.y);
                }
            }
            GlobalStates.overviewOpen = false;
            if (!entry.runInTerminal)
                entry.execute();
            else
                Quickshell.execDetached(["bash", "-c", `${Config.options.apps.terminal} -e '${StringUtils.shellSingleQuoteEscape(entry.command.join(' '))}'`]);
        }

        ParallelAnimation {
            id: openAnim
            NumberAnimation { target: panelWindow; property: "unroll"; from: 0; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 0.5 }
            NumberAnimation { target: panelWindow; property: "sway"; from: 1; to: 0; duration: 460; easing.type: Easing.OutQuad }
            NumberAnimation { target: panelWindow; property: "phase"; from: 0; to: 5.5; duration: 460; easing.type: Easing.OutSine }
        }
        ParallelAnimation {
            id: closeAnim
            onFinished: if (!GlobalStates.overviewOpen) panelWindow.shown = false
            NumberAnimation { target: panelWindow; property: "unroll"; to: 0; duration: 160; easing.type: Easing.InCubic }
            NumberAnimation { target: panelWindow; property: "sway"; to: 0.8; duration: 160 }
            NumberAnimation { target: panelWindow; property: "phase"; to: 7.5; duration: 160 }
        }

        WlrLayershell.namespace: "quickshell:overview"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: GlobalStates.overviewOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        mask: Region {
            item: GlobalStates.overviewOpen ? sheet : null
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Connections {
            target: GlobalStates
            function onOverviewOpenChanged() {
                if (!GlobalStates.overviewOpen) {
                    openAnim.stop();
                    closeAnim.restart();
                    searchWidget.disableExpandAnimation();
                    overviewScope.dontAutoCancelSearch = false;
                    GlobalFocusGrab.dismiss();
                } else {
                    closeAnim.stop();
                    panelWindow.shown = true;
                    openAnim.restart();
                    appGrid.currentIndex = -1;
                    appGrid.positionViewAtBeginning();
                    if (!overviewScope.dontAutoCancelSearch) {
                        searchWidget.cancelSearch();
                    }
                    GlobalFocusGrab.addDismissable(panelWindow);
                }
            }
        }

        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                GlobalStates.overviewOpen = false;
            }
        }

        function setSearchingText(text) {
            searchWidget.setSearchingText(text);
            searchWidget.focusFirstItem();
        }

        Item {
            id: sheet
            readonly property real maxHeight: panelWindow.height - panelWindow.dockSpace - 50
            readonly property real fullHeight: Math.min(maxHeight, searchWidget.implicitHeight + (overviewLoader.item?.implicitHeight ?? 0) + 4 * appGrid.cellHeight + 40)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: panelWindow.dockSpace
            width: Math.min(1400, panelWindow.width - 60)
            height: panelWindow.listing ? Math.min(maxHeight, searchWidget.implicitHeight + 20) : fullHeight
            Behavior on height {
                enabled: GlobalStates.overviewOpen && !panelWindow.moving
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }

            // The effect runs only while the cloth moves; at rest this is a normal panel
            layer.enabled: panelWindow.moving
            layer.smooth: true
            layer.effect: ShaderEffect {
                property real unroll: panelWindow.unroll
                property real sway: panelWindow.sway
                property real phase: panelWindow.phase
                property real w: width
                property real h: height
                mesh: GridMesh {
                    resolution: Qt.size(48, 48)
                }
                vertexShader: panelWindow.shaderPath + "/cloth.vert.qsb"
                fragmentShader: panelWindow.shaderPath + "/cloth.frag.qsb"
            }

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    GlobalStates.overviewOpen = false;
                } else if (event.key === Qt.Key_Down && !panelWindow.listing && !appGrid.activeFocus) {
                    appGrid.currentIndex = 0;
                    appGrid.forceActiveFocus();
                    event.accepted = true;
                }
            }

            Rectangle {
                anchors.fill: parent
                color: Appearance.colors.colLayer0
                border.width: 1
                border.color: Appearance.colors.colLayer0Border
                radius: Appearance.rounding.windowRounding
            }

            ColumnLayout {
                id: columnLayout
                anchors.fill: parent
                anchors.margins: 10
                spacing: 0

                SearchWidget {
                    id: searchWidget
                    embedded: true
                    showResults: panelWindow.listing
                    acceptAction: panelWindow.searching && !panelWindow.listing ? () => panelWindow.launch(panelWindow.apps[0], appGrid.itemAtIndex(0)) : null
                    Layout.alignment: Qt.AlignHCenter | Qt.AlignTop
                    Synchronizer on searchingText {
                        property alias source: panelWindow.searchingText
                    }
                }

                Loader {
                    id: overviewLoader
                    Layout.alignment: Qt.AlignHCenter
                    visible: !panelWindow.listing
                    active: panelWindow.visible && (Config?.options.overview.enable ?? true)
                    sourceComponent: OverviewWidget {
                        screen: panelWindow.screen
                        embedded: true
                        // Fit all workspaces in the sheet, on the wide and on the upright screen
                        scale: Math.min(Config.options.overview.scale, (sheet.width - 90) / Config.options.overview.columns / panelWindow.screen.width, 0.32 / Config.options.overview.rows)
                    }
                }

                Rectangle {
                    visible: !panelWindow.listing
                    Layout.fillWidth: true
                    Layout.leftMargin: 24
                    Layout.rightMargin: 24
                    Layout.bottomMargin: 8
                    implicitHeight: 1
                    color: Appearance.colors.colOutlineVariant
                }

                GridView {
                    id: appGrid
                    visible: !panelWindow.listing
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    clip: true
                    cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 116)))
                    cellHeight: 108
                    boundsBehavior: Flickable.DragOverBounds
                    ScrollBar.vertical: StyledScrollBar {}
                    model: ScriptModel {
                        values: panelWindow.apps
                    }
                    Keys.onReturnPressed: panelWindow.launch(currentItem?.modelData, currentItem)
                    Keys.onEnterPressed: panelWindow.launch(currentItem?.modelData, currentItem)
                    delegate: RippleButton {
                        id: app
                        required property var modelData
                        required property int index
                        width: appGrid.cellWidth - 6
                        height: appGrid.cellHeight - 6
                        buttonRadius: Appearance.rounding.normal
                        colBackground: (GridView.isCurrentItem && appGrid.activeFocus) || (panelWindow.searching && !appGrid.activeFocus && index === 0) ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
                        onClicked: panelWindow.launch(modelData, app)
                        altAction: () => TaskbarApps.togglePin(modelData.id) // Right click: pin to the dock

                        contentItem: Column {
                            spacing: 6
                            topPadding: 6
                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                implicitSize: 48
                                opacity: TaskbarApps.flyingApp === app.modelData.id ? 0 : 1 // It is flying to the dock
                                source: Quickshell.iconPath(app.modelData.icon, "application-x-executable")
                                scale: app.down ? 0.88 : app.hovered ? 1.14 : 1
                                Behavior on scale {
                                    animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
                                }
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: app.modelData.name
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colOnLayer0
                            }
                        }
                    }
                }
            }
        }
    }

    function toggleClipboard() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        overviewScope.dontAutoCancelSearch = true;
        panelWindow.setSearchingText(Config.options.search.prefix.clipboard);
        GlobalStates.overviewOpen = true;
    }

    function toggleEmojis() {
        if (GlobalStates.overviewOpen && overviewScope.dontAutoCancelSearch) {
            GlobalStates.overviewOpen = false;
            return;
        }
        overviewScope.dontAutoCancelSearch = true;
        panelWindow.setSearchingText(Config.options.search.prefix.emojis);
        GlobalStates.overviewOpen = true;
    }

    function toggleApps() { // The drawer already lists every app
        GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
    }

    GlobalShortcut {
        name: "overviewAppsToggle"
        description: "Toggle the list of all apps"

        onPressed: {
            overviewScope.toggleApps();
        }
    }

    IpcHandler {
        target: "search"

        function appsToggle() {
            overviewScope.toggleApps();
        }

        function toggle() {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
        function workspacesToggle() {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
        function find(text: string) { // Opens the drawer already filtered
            overviewScope.dontAutoCancelSearch = true;
            panelWindow.setSearchingText(text);
            GlobalStates.overviewOpen = true;
        }
        function launchFirst() { // Opens the first app of the filtered grid, like Enter
            panelWindow.launch(panelWindow.apps[0], appGrid.itemAtIndex(0));
        }
        function close() {
            GlobalStates.overviewOpen = false;
        }
        function open() {
            GlobalStates.overviewOpen = true;
        }
        function toggleReleaseInterrupt() {
            GlobalStates.superReleaseMightTrigger = false;
        }
        function clipboardToggle() {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "searchToggle"
        description: "Toggles search on press"

        onPressed: {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "overviewWorkspacesClose"
        description: "Closes overview on press"

        onPressed: {
            GlobalStates.overviewOpen = false;
        }
    }
    GlobalShortcut {
        name: "overviewWorkspacesToggle"
        description: "Toggles overview on press"

        onPressed: {
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "searchToggleRelease"
        description: "Toggles search on release"

        onPressed: {
            GlobalStates.superReleaseMightTrigger = true;
        }

        onReleased: {
            if (!GlobalStates.superReleaseMightTrigger) {
                GlobalStates.superReleaseMightTrigger = true;
                return;
            }
            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
        }
    }
    GlobalShortcut {
        name: "searchToggleReleaseInterrupt"
        description: "Interrupts possibility of search being toggled on release. " + "This is necessary because GlobalShortcut.onReleased in quickshell triggers whether or not you press something else while holding the key. " + "To make sure this works consistently, use binditn = MODKEYS, catchall in an automatically triggered submap that includes everything."

        onPressed: {
            GlobalStates.superReleaseMightTrigger = false;
        }
    }
    GlobalShortcut {
        name: "overviewClipboardToggle"
        description: "Toggle clipboard query on overview widget"

        onPressed: {
            overviewScope.toggleClipboard();
        }
    }

    GlobalShortcut {
        name: "overviewEmojiToggle"
        description: "Toggle emoji query on overview widget"

        onPressed: {
            overviewScope.toggleEmojis();
        }
    }
}
