import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

/**
 * One hardware metric: name, percentage, one-minute graph and detail rows.
 * Hover the graph (popup pinned with a click) to read a past value.
 */
Rectangle {
    id: root
    required property string icon
    required property string title
    required property real value // 0-1
    required property list<real> history
    property string subtitle: ""
    property var rows: [] // [[label, value], ...]
    property color accent: value >= 0.9 ? Appearance.colors.colError : Appearance.colors.colPrimary
    default property alias extra: extraColumn.data
    property alias footer: footerColumn.data // below the rows

    implicitWidth: 250
    implicitHeight: column.implicitHeight + 20
    radius: Appearance.rounding.small
    color: Appearance.colors.colLayer1

    ColumnLayout {
        id: column
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: 10
        }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            MaterialSymbol {
                text: root.icon
                fill: 1
                iconSize: Appearance.font.pixelSize.larger
                color: root.accent
            }
            StyledText {
                text: root.title
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
            StyledText {
                Layout.fillWidth: true
                text: root.subtitle
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }
            StyledText {
                text: `${Math.round(root.value * 100)}%`
                font {
                    family: Appearance.font.family.numbers
                    pixelSize: Appearance.font.pixelSize.huge
                }
                color: root.accent
            }
        }

        MetricGraph {
            Layout.fillWidth: true
            values: root.history
            accent: root.accent
        }

        ColumnLayout {
            id: extraColumn
            Layout.fillWidth: true
            visible: children.length > 0
        }

        Repeater {
            model: root.rows.length
            RowLayout {
                id: detail
                required property int index
                Layout.fillWidth: true
                StyledText {
                    text: root.rows[detail.index]?.[0] ?? ""
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                }
                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    text: root.rows[detail.index]?.[1] ?? ""
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colOnLayer1
                }
            }
        }

        ColumnLayout {
            id: footerColumn
            Layout.fillWidth: true
            visible: children.length > 0
            spacing: 6
        }
    }
}
