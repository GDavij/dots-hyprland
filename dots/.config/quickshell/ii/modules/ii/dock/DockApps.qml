pragma ComponentBehavior: Bound
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root
    property real maxWindowPreviewHeight: 200
    property real maxWindowPreviewWidth: 300
    property real windowControlsHeight: 30
    property real buttonPadding: 5

    property Item lastHoveredButton: null
    property bool buttonHovered: false
    property bool requestDockShow: previewPopup.show

    // Dragging: the icon follows the pointer and its neighbours make room. The order is saved
    // only after the drop, because changing the model mid-drag swaps the icons' delegates
    property string dragId: ""
    readonly property bool dragging: dragId !== ""
    property int dragFrom: -1
    property int dragSlot: -1
    property real dragStep: 0
    property real dragCenter: 0 // Where the icon's centre should be, in the list's coordinates
    property real dragGrab: 0

    function shiftFor(index) {
        if (!dragging || index === dragFrom)
            return 0;
        if (index > dragFrom && index <= dragSlot)
            return -dragStep;
        if (index < dragFrom && index >= dragSlot)
            return dragStep;
        return 0;
    }

    function startDrag(button, index, sceneX) {
        dropAnim.complete();
        dragFrom = index;
        dragSlot = index;
        dragStep = button.width + listView.spacing;
        dragGrab = listView.contentItem.mapFromItem(null, sceneX, 0).x - button.x - button.width / 2;
        dragCenter = button.x + button.width / 2;
        dragId = button.appToplevel.appId;
    }

    function moveDrag(sceneX) {
        if (!dragging)
            return;
        dragCenter = listView.contentItem.mapFromItem(null, sceneX, 0).x - dragGrab;
        const pinnedCount = Config.options.dock.pinnedApps.length;
        const slot = Math.max(0, Math.round((dragCenter - (dragStep - listView.spacing) / 2) / dragStep));
        if (dragFrom < pinnedCount)
            dragSlot = Math.min(slot, pinnedCount - 1);
        else // An open app that is not pinned: pinned where it lands, or it goes back
            dragSlot = slot <= pinnedCount - 1 ? slot : dragFrom;
    }

    function endDrag(button) {
        if (!dragging)
            return;
        dropAnim.to = (dragSlot === dragFrom ? button.x : dragSlot * dragStep) + button.width / 2;
        dropAnim.restart();
    }

    property bool settling: false
    Timer {
        id: settleTimer
        interval: 120
        onTriggered: root.settling = false
    }

    NumberAnimation {
        id: dropAnim
        target: root
        property: "dragCenter"
        duration: 160
        easing.type: Easing.OutCubic
        onFinished: {
            const id = root.dragId, slot = root.dragSlot, moved = root.dragSlot !== root.dragFrom;
            root.settling = true; // The icons are already in place, so the list must not animate them again
            root.dragId = "";
            if (moved)
                TaskbarApps.placePinned(id, slot);
            settleTimer.restart();
        }
    }

    Layout.fillHeight: true
    Layout.topMargin: Appearance.sizes.hyprlandGapsOut
    implicitWidth: listView.implicitWidth

    // Centre of an app's icon on the screen, for the icon that flies in from the drawer
    function iconCenter(appId, screenWidth, screenHeight) {
        const index = TaskbarApps.apps.findIndex(a => a.appId === appId.toLowerCase());
        const item = index >= 0 ? listView.itemAtIndex(index) : null;
        const dockHeight = root.QsWindow.window?.height ?? 75;
        const middle = screenHeight - dockHeight / 2;
        if (!item)
            return Qt.point(screenWidth / 2, middle);
        const p = item.mapToItem(null, item.width / 2, item.height / 2);
        return Qt.point(p.x, screenHeight - dockHeight + p.y);
    }

    function popupCenterXForButton(button) {
        if (!button || !root.QsWindow)
            return 0;
        return root.QsWindow.mapFromItem(button, button.width / 2, 0).x;
    }

    StyledListView {
        id: listView
        spacing: 2
        orientation: ListView.Horizontal
        interactive: false // Everything fits; dragging moves an icon, not the list
        // Icons slide sideways to make or close the gap, and fade instead of vanishing
        add: Transition {
            enabled: !root.settling
            NumberAnimation { properties: "opacity,scale"; from: 0; to: 1; duration: 320; easing.type: Easing.OutCubic }
        }
        addDisplaced: Transition {
            enabled: !root.settling
            NumberAnimation { property: "x"; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { properties: "opacity,scale"; to: 1; duration: 250 }
        }
        removeDisplaced: Transition {
            enabled: !root.settling
            NumberAnimation { property: "x"; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { properties: "opacity,scale"; to: 1; duration: 250 }
        }
        remove: Transition {
            enabled: !root.settling
            NumberAnimation { properties: "opacity,scale"; to: 0; duration: 320; easing.type: Easing.InOutCubic }
        }
        anchors {
            top: parent.top
            bottom: parent.bottom
        }
        implicitWidth: contentWidth

        Behavior on implicitWidth {
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        model: ScriptModel {
            objectProp: "appId"
            values: TaskbarApps.apps
        }
        delegate: DockAppButton {
            required property var modelData
            required property int index
            listIndex: index
            appToplevel: modelData
            appListRoot: root

            topInset: Appearance.sizes.hyprlandGapsOut + root.buttonPadding
            bottomInset: Appearance.sizes.hyprlandGapsOut + root.buttonPadding
        }
    }

    PopupWindow {
        id: previewPopup
        property var appTopLevel: root.lastHoveredButton?.appToplevel

        property bool shouldShow: !root.dragging && (popupMouseArea.containsMouse || root.buttonHovered) && appTopLevel && appTopLevel.toplevels && appTopLevel.toplevels.length > 0

        property bool show: false
        property real cachedCenterX: 0

        Connections {
            target: root
            function onLastHoveredButtonChanged() {
                if (root.lastHoveredButton && root.QsWindow)
                    previewPopup.cachedCenterX = root.popupCenterXForButton(root.lastHoveredButton);
            }
            function onButtonHoveredChanged() {
                if (root.buttonHovered && root.lastHoveredButton && root.QsWindow)
                    previewPopup.cachedCenterX = root.popupCenterXForButton(root.lastHoveredButton);
                updateTimer.restart();
            }
        }

        onShouldShowChanged: {
            updateTimer.restart();
        }

        Timer {
            id: updateTimer
            interval: 100
            onTriggered: {
                previewPopup.show = previewPopup.shouldShow;
            }
        }

        anchor {
            window: root.QsWindow.window
            adjustment: PopupAdjustment.None
            gravity: Edges.Top | Edges.Right
            edges: Edges.Top | Edges.Left
        }

        visible: popupBackground.opacity > 0
        color: "transparent"
        implicitWidth: root.QsWindow.window?.width ?? 1
        implicitHeight: popupMouseArea.implicitHeight + root.windowControlsHeight + Appearance.sizes.elevationMargin * 2

        MouseArea {
            id: popupMouseArea
            anchors.bottom: parent.bottom
            implicitWidth: popupBackground.implicitWidth + Appearance.sizes.elevationMargin * 2
            implicitHeight: root.maxWindowPreviewHeight + root.windowControlsHeight + Appearance.sizes.elevationMargin * 2
            hoverEnabled: true
            x: previewPopup.cachedCenterX - width / 2

            StyledRectangularShadow {
                target: popupBackground
                opacity: previewPopup.show ? 1 : 0
                visible: opacity > 0
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }

            Rectangle {
                id: popupBackground
                property real padding: 5
                opacity: previewPopup.show ? 1 : 0
                visible: opacity > 0
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
                clip: true
                color: Appearance.m3colors.m3surfaceContainer
                radius: Appearance.rounding.normal
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Appearance.sizes.elevationMargin
                anchors.horizontalCenter: parent.horizontalCenter
                implicitHeight: previewRowLayout.implicitHeight + padding * 2
                implicitWidth: previewRowLayout.implicitWidth + padding * 2
                Behavior on implicitWidth {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
                Behavior on implicitHeight {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }

                RowLayout {
                    id: previewRowLayout
                    anchors.centerIn: parent
                    Repeater {
                        model: ScriptModel {
                            values: previewPopup.appTopLevel?.toplevels ?? []
                        }
                        RippleButton {
                            id: windowButton
                            Layout.fillHeight: true
                            required property var modelData
                            padding: 0
                            middleClickAction: () => {
                                windowButton.modelData?.close();
                            }
                            onClicked: {
                                windowButton.modelData?.activate();
                            }
                            contentItem: ColumnLayout {
                                implicitWidth: screencopyView.implicitWidth
                                implicitHeight: screencopyView.implicitHeight

                                ButtonGroup {
                                    contentWidth: parent.width - anchors.margins * 2
                                    StyledText {
                                        Layout.margins: 5
                                        Layout.fillWidth: true
                                        font.pixelSize: Appearance.font.pixelSize.small
                                        text: windowButton.modelData?.title
                                        elide: Text.ElideRight
                                        color: Appearance.m3colors.m3onSurface
                                    }
                                    GroupButton {
                                        id: closeButton
                                        colBackground: ColorUtils.transparentize(Appearance.colors.colSurfaceContainer)
                                        baseWidth: root.windowControlsHeight
                                        baseHeight: root.windowControlsHeight
                                        buttonRadius: Appearance.rounding.full
                                        contentItem: MaterialSymbol {
                                            anchors.centerIn: parent
                                            horizontalAlignment: Text.AlignHCenter
                                            text: "close"
                                            iconSize: Appearance.font.pixelSize.normal
                                            color: Appearance.m3colors.m3onSurface
                                        }
                                        onClicked: {
                                            windowButton.modelData?.close();
                                        }
                                    }
                                }
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    implicitHeight: screencopyView.height
                                    implicitWidth: screencopyView.width
                                    ScreencopyView {
                                        id: screencopyView
                                        anchors.centerIn: parent
                                        captureSource: windowButton.modelData
                                        live: true
                                        paintCursor: true
                                        constraintSize: Qt.size(root.maxWindowPreviewWidth, root.maxWindowPreviewHeight)
                                        layer.enabled: true
                                        layer.effect: OpacityMask {
                                            maskSource: Rectangle {
                                                width: screencopyView.width
                                                height: screencopyView.height
                                                radius: Appearance.rounding.small
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
