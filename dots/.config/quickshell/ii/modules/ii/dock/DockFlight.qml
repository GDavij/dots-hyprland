import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

// Carries the icon of a clicked app from the drawer to its place in the dock.
PanelWindow {
    id: root
    required property var dockApps // Where the icon lands
    property string appId: ""
    property string icon: ""
    property point from: Qt.point(0, 0)
    property real progress: 0

    visible: flight.running
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:dockFlight"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    mask: Region {} // Clicks pass through

    Connections {
        target: TaskbarApps
        function onFlightRequested(appId, icon, screenName, x, y) {
            if (screenName !== root.screen?.name)
                return;
            root.appId = appId;
            root.icon = icon;
            root.from = Qt.point(x, y);
            TaskbarApps.flyingApp = appId;
            flight.restart();
        }
    }

    SequentialAnimation {
        id: flight
        NumberAnimation {
            target: root
            property: "progress"
            from: 0
            to: 1
            duration: 340
            easing.type: Easing.InOutCubic
        }
        ScriptAction {
            script: TaskbarApps.flyingApp = ""
        }
    }

    IconImage {
        // The dock grows while the icon flies, so the landing place is read on every frame
        readonly property point to: root.progress >= 0 ? root.dockApps.iconCenter(root.appId, root.width, root.height) : Qt.point(0, 0)
        readonly property real lift: Math.sin(root.progress * Math.PI) * 70
        implicitSize: 48 + Math.sin(root.progress * Math.PI) * 14 - 13 * root.progress
        x: root.from.x + (to.x - root.from.x) * root.progress - width / 2
        y: root.from.y + (to.y - root.from.y) * root.progress - lift - height / 2
        source: root.icon
    }
}
