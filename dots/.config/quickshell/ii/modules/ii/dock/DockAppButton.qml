import qs.services
import qs.modules.common
import qs.modules.common.functions
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

DockButton {
    id: root
    property var appToplevel
    property var appListRoot
    property int lastFocused: -1
    property real iconSize: 35
    property real countDotWidth: 10
    property real countDotHeight: 4
    property bool appIsActive: appToplevel.toplevels.find(t => (t.activated == true)) !== undefined

    readonly property bool isSeparator: appToplevel.appId === "SEPARATOR"
    property var desktopEntry: DesktopEntries.heuristicLookup(appToplevel.appId)
    readonly property bool launching: !isSeparator && TaskbarApps.isLaunching(appToplevel.appId)
    readonly property bool arriving: TaskbarApps.flyingApp.toLowerCase() === appToplevel.appId.toLowerCase()
    enabled: !isSeparator
    implicitWidth: isSeparator ? 1 : implicitHeight - topInset - bottomInset

    // Drag sideways to change the order (see DockApps)
    property int listIndex: -1
    readonly property bool dragged: appListRoot.dragId === appToplevel.appId
    property real shift: appListRoot.shiftFor(listIndex)
    Behavior on shift {
        enabled: !root.appListRoot.settling // After the drop the model has the new order, so the gap must close at once
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    z: dragged ? 10 : 0
    transform: Translate {
        x: root.dragged ? root.appListRoot.dragCenter - root.x - root.width / 2 : root.shift
    }
    DragHandler { // On the button itself: an item above it would swallow plain clicks
        enabled: !root.isSeparator
        target: null
        yAxis.enabled: false
        acceptedButtons: Qt.LeftButton
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        onActiveChanged: {
            if (active)
                root.appListRoot.startDrag(root, root.listIndex, centroid.scenePressPosition.x);
            else
                root.appListRoot.endDrag(root);
        }
        onCentroidChanged: if (active) root.appListRoot.moveDrag(centroid.scenePosition.x)
    }

    Connections {
        target: DesktopEntries

        function onApplicationsChanged() {
            root.desktopEntry = DesktopEntries.heuristicLookup(appToplevel.appId);
        }
    }

    Loader {
        active: isSeparator
        anchors {
            fill: parent
            topMargin: dockVisualBackground.margin + dockRow.padding + Appearance.rounding.normal
            bottomMargin: dockVisualBackground.margin + dockRow.padding + Appearance.rounding.normal
        }
        sourceComponent: DockSeparator {}
    }

    Loader {
        anchors.fill: parent
        active: appToplevel.toplevels.length > 0
        sourceComponent: MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                appListRoot.lastHoveredButton = root
                appListRoot.buttonHovered = true
                lastFocused = appToplevel.toplevels.length - 1
            }
            onExited: {
                if (appListRoot.lastHoveredButton === root) {
                    appListRoot.buttonHovered = false
                }
            }
        }
    }

    onClicked: {
        if (appToplevel.toplevels.length === 0) {
            if (root.launching)
                return; // Already on its way
            TaskbarApps.markLaunching(appToplevel.appId);
            root.desktopEntry?.execute();
            return;
        }
        lastFocused = (lastFocused + 1) % appToplevel.toplevels.length
        appToplevel.toplevels[lastFocused].activate()
    }

    middleClickAction: () => {
        TaskbarApps.markLaunching(appToplevel.appId);
        root.desktopEntry?.execute();
    }

    altAction: () => {
        TaskbarApps.togglePin(appToplevel.appId);
    }

    contentItem: Loader {
        active: !isSeparator
        sourceComponent: Item {
            anchors.centerIn: parent
            // Icons grow and lift under the pointer, and give way when pressed
            scale: root.dragged ? 1.2 : root.down ? 0.88 : root.hovered && !root.appListRoot.dragging ? 1.16 : 1
            transformOrigin: Item.Bottom
            opacity: root.arriving ? 0 : 1 // The flying icon stands in for it until it lands

            // Floats until the app's window opens, then settles back softly
            property real float: 0
            transform: Translate {
                y: -float
            }
            SequentialAnimation on float {
                id: floating
                running: root.launching && !root.arriving
                loops: Animation.Infinite
                NumberAnimation { to: 9; duration: 520; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 520; easing.type: Easing.InOutSine }
                onStopped: settle.restart()
            }
            NumberAnimation on float {
                id: settle
                running: false
                to: 0
                duration: 400
                easing.type: Easing.OutBack
            }
            Behavior on scale {
                animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
            }

            Loader {
                id: iconImageLoader
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                active: !root.isSeparator
                sourceComponent: IconImage {
                    source: Quickshell.iconPath(AppSearch.guessIcon(appToplevel.appId), "image-missing")
                    implicitSize: root.iconSize
                }
            }

            Loader {
                active: Config.options.dock.monochromeIcons
                anchors.fill: iconImageLoader
                sourceComponent: Item {
                    Desaturate {
                        id: desaturatedIcon
                        visible: false // There's already color overlay
                        anchors.fill: parent
                        source: iconImageLoader
                        desaturation: 0.8
                    }
                    ColorOverlay {
                        anchors.fill: desaturatedIcon
                        source: desaturatedIcon
                        color: ColorUtils.transparentize(Appearance.colors.colPrimary, 0.9)
                    }
                }
            }

            RowLayout {
                spacing: 3
                anchors {
                    top: iconImageLoader.bottom
                    topMargin: 2
                    horizontalCenter: parent.horizontalCenter
                }
                Repeater {
                    model: Math.min(appToplevel.toplevels.length, 3)
                    delegate: Rectangle {
                        required property int index
                        radius: Appearance.rounding.full
                        implicitWidth: (appToplevel.toplevels.length <= 3) ? 
                            root.countDotWidth : root.countDotHeight // Circles when too many
                        implicitHeight: root.countDotHeight
                        color: appIsActive ? Appearance.colors.colPrimary : ColorUtils.transparentize(Appearance.colors.colOnLayer0, 0.4)
                    }
                }
            }
        }
    }
}
