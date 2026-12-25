import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Io
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Hyprland

Scope { // Scope
    id: root
    property bool pinned: Config.options?.dock.pinnedOnStartup ?? false // The pin button saves this

    Variants {
        // For each monitor
        model: Quickshell.screens

        PanelWindow {
            id: dockRoot
            // Window
            required property var modelData
            screen: modelData
            visible: !GlobalStates.screenLocked

            readonly property bool drawerOpen: GlobalStates.overviewOpen && Hyprland.focusedMonitor?.name === modelData.name
            readonly property bool wanted: root.pinned || dockApps.dragging || TaskbarApps.launching.length > 0 || (Config.options?.dock.hoverToReveal && dockMouseArea.containsMouse) || dockApps.requestDockShow || drawerOpen || emptyDesktop

            // Closing an app leaves no active window for a moment; only a lasting gap shows the dock
            readonly property bool noActiveWindow: !ToplevelManager.activeToplevel?.activated
            property bool emptyDesktop: false
            onNoActiveWindowChanged: updateEmpty()
            function updateEmpty() {
                if (noActiveWindow) {
                    emptyTimer.restart();
                } else {
                    emptyTimer.stop();
                    emptyDesktop = false;
                }
            }
            Timer {
                id: emptyTimer
                interval: 500
                onTriggered: dockRoot.emptyDesktop = true
            }

            // When unpinned, the dock waits a moment before it slides away
            property bool reveal: false
            onWantedChanged: updateReveal()
            function updateReveal() {
                if (wanted) {
                    lingerTimer.stop();
                    reveal = true;
                } else {
                    lingerTimer.restart();
                }
            }
            Timer {
                id: lingerTimer
                interval: 250
                onTriggered: dockRoot.reveal = false
            }

            DockFlight {
                screen: dockRoot.modelData
                dockApps: dockApps
            }

            anchors {
                bottom: true
                left: true
                right: true
            }

            exclusiveZone: root.pinned ? implicitHeight - (Appearance.sizes.hyprlandGapsOut) - (Appearance.sizes.elevationMargin - Appearance.sizes.hyprlandGapsOut) : 0

            implicitWidth: dockBackground.implicitWidth
            WlrLayershell.namespace: "quickshell:dock"
            color: "transparent"
            Component.onCompleted: {
                updateEmpty();
                updateReveal();
                GlobalFocusGrab.addPersistent(dockRoot); // A click here must not count as a click outside the drawer
            }
            Component.onDestruction: GlobalFocusGrab.removePersistent(dockRoot)

            implicitHeight: (Config.options?.dock.height ?? 70) + Appearance.sizes.elevationMargin + Appearance.sizes.hyprlandGapsOut

            mask: Region {
                item: dockMouseArea
            }

            MouseArea {
                id: dockMouseArea
                height: parent.height
                anchors {
                    top: parent.top
                    topMargin: dockRoot.reveal ? 0 : Config.options?.dock.hoverToReveal ? (dockRoot.implicitHeight - Config.options.dock.hoverRegionHeight) : (dockRoot.implicitHeight + 1)
                    horizontalCenter: parent.horizontalCenter
                }
                implicitWidth: dockHoverRegion.implicitWidth + Appearance.sizes.elevationMargin * 2
                hoverEnabled: true

                Behavior on anchors.topMargin {
                    NumberAnimation { duration: 240; easing.type: Easing.InOutCubic }
                }

                Item {
                    id: dockHoverRegion
                    anchors.fill: parent
                    implicitWidth: dockBackground.implicitWidth

                    Item { // Wrapper for the dock background
                        id: dockBackground
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            horizontalCenter: parent.horizontalCenter
                        }

                        implicitWidth: dockRow.implicitWidth + 5 * 2
                        height: parent.height - Appearance.sizes.elevationMargin - Appearance.sizes.hyprlandGapsOut

                        StyledRectangularShadow {
                            target: dockVisualBackground
                        }
                        Rectangle { // The real rectangle that is visible
                            id: dockVisualBackground
                            property real margin: Appearance.sizes.elevationMargin
                            anchors.fill: parent
                            anchors.topMargin: Appearance.sizes.elevationMargin
                            anchors.bottomMargin: Appearance.sizes.hyprlandGapsOut
                            color: Appearance.colors.colLayer0
                            border.width: 1
                            border.color: Appearance.colors.colLayer0Border
                            radius: Appearance.rounding.windowRounding
                        }

                        RowLayout {
                            id: dockRow
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 3
                            property real padding: 5

                            DockButton { // Pin: keeps the dock on screen, or lets it hide
                                Layout.fillHeight: true
                                onClicked: Config.options.dock.pinnedOnStartup = !root.pinned
                                topInset: Appearance.sizes.hyprlandGapsOut + dockRow.padding
                                bottomInset: Appearance.sizes.hyprlandGapsOut + dockRow.padding
                                contentItem: MaterialSymbol {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: parent.width / 2.4
                                    text: "keep"
                                    fill: root.pinned ? 1 : 0
                                    rotation: root.pinned ? 0 : 45
                                    color: root.pinned ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
                                    Behavior on rotation {
                                        animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                                    }
                                }
                            }
                            DockSeparator {}
                            DockApps {
                                id: dockApps
                                buttonPadding: dockRow.padding
                            }
                            DockSeparator {}
                            DockButton {
                                Layout.fillHeight: true
                                onClicked: GlobalStates.overviewOpen = !GlobalStates.overviewOpen
                                topInset: Appearance.sizes.hyprlandGapsOut + dockRow.padding
                                bottomInset: Appearance.sizes.hyprlandGapsOut + dockRow.padding
                                contentItem: MaterialSymbol {
                                    anchors.fill: parent
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: parent.width / 2
                                    text: dockRoot.drawerOpen ? "keyboard_arrow_down" : "apps"
                                    scale: parent.hovered ? 1.15 : 1
                                    Behavior on scale {
                                        animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
                                    }
                                    color: Appearance.colors.colOnLayer0
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
