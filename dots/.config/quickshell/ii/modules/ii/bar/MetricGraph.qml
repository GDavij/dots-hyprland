import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick

// Last-minute graph. Hover it to read a past value.
Rectangle {
    id: graphBox
    property list<real> values
    property color accent
    implicitHeight: 56
    radius: Appearance.rounding.unsharpenmore
    color: Appearance.colors.colSecondaryContainer
    clip: true

    Graph {
        anchors.fill: parent
        values: graphBox.values
        points: probe.span // fills the box from the start
        alignment: Graph.Alignment.Right
        color: graphBox.accent
    }

    MouseArea {
        id: probe
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        readonly property int span: Math.max(2, graphBox.values.length)
        readonly property int ago: Math.round((1 - mouseX / width) * (span - 1))
        readonly property real past: graphBox.values[graphBox.values.length - 1 - ago] ?? -1
    }
    Rectangle {
        visible: probe.containsMouse && probe.past >= 0
        x: probe.mouseX
        width: 1
        height: parent.height
        color: Appearance.colors.colOnSecondaryContainer
    }
    StyledText {
        visible: probe.containsMouse && probe.past >= 0
        x: Math.max(4, Math.min(probe.mouseX + 6, parent.width - width - 4))
        y: 2
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colOnSecondaryContainer
        text: `${Math.round(probe.past * 100)}% · ${Math.round(probe.ago * ResourceUsage.historyInterval / 1000)}s`
    }
}
