import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

StyledPopup {
    id: root
    // Click the bar indicators to keep the popup open and hover the graphs
    property bool pinned: false
    active: (hoverTarget?.containsMouse ?? false) || pinned

    function gb(kb) {
        return (kb / (1024 * 1024)).toFixed(1);
    }

    GridLayout {
        anchors.centerIn: parent
        columns: 2
        rowSpacing: 8
        columnSpacing: 8

        MetricCard {
            Layout.fillHeight: true
            icon: "memory"
            title: "CPU"
            subtitle: `${ResourceUsage.cpuTemperature}°C`
            value: ResourceUsage.cpuUsage
            history: ResourceUsage.cpuUsageHistory
            rows: [
                [Translation.tr("Model"), ResourceUsage.cpuModel],
                [Translation.tr("Fastest core"), `${(ResourceUsage.cpuMaxMHz / 1000).toFixed(2)} GHz`],
                [Translation.tr("Average"), `${(ResourceUsage.cpuAverageMHz / 1000).toFixed(2)} GHz`],
                [Translation.tr("Load (1, 5, 15 min)"), ResourceUsage.loadAverage]
            ]

            RowLayout { // One bar per thread
                Layout.fillWidth: true
                spacing: 3
                Repeater {
                    model: ResourceUsage.cpuCoreUsage.length
                    Rectangle {
                        id: core
                        required property int index
                        readonly property real load: ResourceUsage.cpuCoreUsage[index] ?? 0
                        Layout.fillWidth: true
                        implicitHeight: 24
                        radius: 2
                        color: Appearance.colors.colSecondaryContainer
                        Rectangle {
                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                            }
                            height: parent.height * core.load
                            radius: 2
                            color: core.load >= 0.9 ? Appearance.colors.colError : Appearance.colors.colPrimary
                        }
                    }
                }
            }
        }

        MetricCard {
            Layout.fillHeight: true
            visible: ResourceUsage.gpuAvailable
            icon: "developer_board"
            title: "GPU"
            subtitle: `${ResourceUsage.gpuTemperature}°C`
            value: ResourceUsage.gpuUsage
            history: ResourceUsage.gpuUsageHistory
            rows: [
                [Translation.tr("Model"), ResourceUsage.gpuName.replace("NVIDIA GeForce ", "")],
                [Translation.tr("Clock"), `${ResourceUsage.gpuClockMHz} MHz`],
                [Translation.tr("Memory clock"), `${ResourceUsage.gpuMemoryClockMHz} MHz`],
                [Translation.tr("Power"), `${Math.round(ResourceUsage.gpuPower)} / ${Math.round(ResourceUsage.gpuPowerLimit)} W`],
                [Translation.tr("Fan"), `${ResourceUsage.gpuFan}%`]
            ]
        }

        MetricCard {
            Layout.fillHeight: true
            icon: "memory_alt"
            title: "RAM"
            value: ResourceUsage.memoryUsedPercentage
            history: ResourceUsage.memoryUsageHistory
            rows: [
                [Translation.tr("Used / total"), `${root.gb(ResourceUsage.memoryUsed)} / ${root.gb(ResourceUsage.memoryTotal)} GB`],
                [Translation.tr("Usable"), `${root.gb(ResourceUsage.memoryFree)} GB`],
                [Translation.tr("Clock"), ResourceUsage.memoryClock],
                [Translation.tr("Speed"), ResourceUsage.memorySpeed],
                [Translation.tr("Model"), ResourceUsage.memoryModel]
            ]
            footer: [
                RowLayout {
                    Layout.fillWidth: true
                    StyledText {
                        Layout.fillWidth: true
                        text: "Swap"
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        text: `${Math.round(ResourceUsage.swapUsedPercentage * 100)}%`
                        font.pixelSize: Appearance.font.pixelSize.normal
                        color: Appearance.colors.colTertiary
                    }
                },
                MetricGraph {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    values: ResourceUsage.swapUsageHistory
                    accent: Appearance.colors.colTertiary
                },
                RowLayout {
                    Layout.fillWidth: true
                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Used / total")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                    StyledText {
                        text: `${root.gb(ResourceUsage.swapUsed)} / ${root.gb(ResourceUsage.swapTotal)} GB`
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnLayer1
                    }
                }
            ]
        }

        MetricCard {
            Layout.fillHeight: true
            visible: ResourceUsage.gpuAvailable
            icon: "sd_card"
            title: "VRAM"
            value: ResourceUsage.gpuMemoryUsedPercentage
            history: ResourceUsage.gpuMemoryUsageHistory
            rows: [
                [Translation.tr("Used / total"), `${(ResourceUsage.gpuMemoryUsedMiB / 1024).toFixed(1)} / ${(ResourceUsage.gpuMemoryTotalMiB / 1024).toFixed(1)} GB`],
                [Translation.tr("Free"), `${((ResourceUsage.gpuMemoryTotalMiB - ResourceUsage.gpuMemoryUsedMiB) / 1024).toFixed(1)} GB`]
            ]
        }
    }
}
