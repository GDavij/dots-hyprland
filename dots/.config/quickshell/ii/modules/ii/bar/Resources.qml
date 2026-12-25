import qs.modules.common
import qs.services
import QtQuick
import QtQuick.Layouts

MouseArea {
    id: root
    property bool borderless: Config.options.bar.borderless
    property bool alwaysShowAllResources: false
    implicitWidth: rowLayout.implicitWidth + rowLayout.anchors.leftMargin + rowLayout.anchors.rightMargin
    implicitHeight: Appearance.sizes.barHeight
    hoverEnabled: !Config.options.bar.tooltips.clickToShow
    onClicked: popup.pinned = !popup.pinned

    RowLayout {
        id: rowLayout

        spacing: 0
        anchors.fill: parent
        anchors.leftMargin: 4
        anchors.rightMargin: 4

        // Same order as the cards in the popup
        Resource {
            iconName: "memory"
            percentage: ResourceUsage.cpuUsage
            warningThreshold: Config.options.bar.resources.cpuWarningThreshold
        }

        Resource {
            iconName: "developer_board"
            percentage: ResourceUsage.gpuUsage
            shown: ResourceUsage.gpuAvailable
            Layout.leftMargin: shown ? 6 : 0
            warningThreshold: Config.options.bar.resources.cpuWarningThreshold
        }

        Resource {
            iconName: "memory_alt"
            percentage: ResourceUsage.memoryUsedPercentage
            Layout.leftMargin: shown ? 6 : 0
            warningThreshold: Config.options.bar.resources.memoryWarningThreshold
        }

        Resource {
            iconName: "swap_horiz"
            percentage: ResourceUsage.swapUsedPercentage
            shown: ResourceUsage.swapTotal > 1
            Layout.leftMargin: shown ? 6 : 0
            warningThreshold: Config.options.bar.resources.swapWarningThreshold
        }

        Resource {
            iconName: "sd_card"
            percentage: ResourceUsage.gpuMemoryUsedPercentage
            shown: ResourceUsage.gpuAvailable
            Layout.leftMargin: shown ? 6 : 0
            warningThreshold: Config.options.bar.resources.memoryWarningThreshold
        }
    }

    ResourcesPopup {
        id: popup
        hoverTarget: root
    }
}
