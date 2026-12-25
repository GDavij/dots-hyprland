pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Simple polled resource usage service with RAM, Swap, and CPU usage.
 */
Singleton {
    id: root
	property real memoryTotal: 1
	property real memoryFree: 0
	property real memoryUsed: memoryTotal - memoryFree
    property real memoryUsedPercentage: memoryUsed / memoryTotal
    property real swapTotal: 1
	property real swapFree: 0
	property real swapUsed: swapTotal - swapFree
    property real swapUsedPercentage: swapTotal > 0 ? (swapUsed / swapTotal) : 0
    property real cpuUsage: 0
    // GPU (NVIDIA) – streamed from a persistent nvidia-smi process
    property bool gpuAvailable: false
    property real gpuUsage: 0
    property real gpuMemoryUsedMiB: 0
    property real gpuMemoryTotalMiB: 1
    property real gpuMemoryUsedPercentage: gpuMemoryTotalMiB > 0 ? gpuMemoryUsedMiB / gpuMemoryTotalMiB : 0
    property real gpuTemperature: 0
    property string gpuName: ""
    property int gpuClockMHz: 0
    property int gpuMaxClockMHz: 0
    property int gpuMemoryClockMHz: 0
    property real gpuPower: 0
    property real gpuPowerLimit: 0
    property int gpuFan: 0
    // CPU details, read once per second
    property list<real> cpuCoreUsage: []
    property int cpuTemperature: 0
    property string cpuModel: ""
    property string memoryModel: "--"
    property string memorySpeed: "--"
    property string memoryClock: "--"
    property real cpuMaxMHz: 0
    property real cpuAverageMHz: 0
    property string loadAverage: "--"
    // Sampling interval for the hardware monitor (ms)
    readonly property int sampleInterval: 100
    property var cpuSamples: []
    property real lastCpuUpdate: 0
    property var previousCoreStats: []
    // Time between two graph points (ms)
    readonly property int historyInterval: 200

    property string maxAvailableMemoryString: kbToGbString(ResourceUsage.memoryTotal)
    property string maxAvailableSwapString: kbToGbString(ResourceUsage.swapTotal)
    property string maxAvailableCpuString: "--"

    readonly property int historyLength: 300 // one minute
    property list<real> cpuUsageHistory: []
    property list<real> memoryUsageHistory: []
    property list<real> swapUsageHistory: []
    property list<real> gpuUsageHistory: []
    property list<real> gpuMemoryUsageHistory: []

    function kbToGbString(kb) {
        return (kb / (1024 * 1024)).toFixed(1) + " GB";
    }

    function updateMemoryUsageHistory() {
        memoryUsageHistory = [...memoryUsageHistory, memoryUsedPercentage]
        if (memoryUsageHistory.length > historyLength) {
            memoryUsageHistory.shift()
        }
    }
    function updateSwapUsageHistory() {
        swapUsageHistory = [...swapUsageHistory, swapUsedPercentage]
        if (swapUsageHistory.length > historyLength) {
            swapUsageHistory.shift()
        }
    }
    function updateCpuUsageHistory() {
        cpuUsageHistory = [...cpuUsageHistory, cpuUsage]
        if (cpuUsageHistory.length > historyLength) {
            cpuUsageHistory.shift()
        }
    }
    function updateGpuUsageHistory() {
        gpuUsageHistory = [...gpuUsageHistory, gpuUsage]
        if (gpuUsageHistory.length > historyLength) {
            gpuUsageHistory.shift()
        }
        gpuMemoryUsageHistory = [...gpuMemoryUsageHistory, gpuMemoryUsedPercentage]
        if (gpuMemoryUsageHistory.length > historyLength) {
            gpuMemoryUsageHistory.shift()
        }
    }
    function updateHistories() {
        updateMemoryUsageHistory()
        updateSwapUsageHistory()
        updateCpuUsageHistory()
        if (gpuAvailable) updateGpuUsageHistory()
    }

	Timer {
		interval: 1
        running: true 
        repeat: true
		onTriggered: {
            // Reload files
            fileMeminfo.reload()
            fileStat.reload()

            // Parse memory and swap usage
            const textMeminfo = fileMeminfo.text()
            memoryTotal = Number(textMeminfo.match(/MemTotal: *(\d+)/)?.[1] ?? 1)
            memoryFree = Number(textMeminfo.match(/MemAvailable: *(\d+)/)?.[1] ?? 0)
            swapTotal = Number(textMeminfo.match(/SwapTotal: *(\d+)/)?.[1] ?? 1)
            swapFree = Number(textMeminfo.match(/SwapFree: *(\d+)/)?.[1] ?? 0)

            // Parse CPU usage
            const textStat = fileStat.text()
            const cpuLine = textStat.match(/^cpu\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/)
            if (cpuLine) {
                const stats = cpuLine.slice(1).map(Number)
                const now = {
                    time: Date.now(),
                    total: stats.reduce((a, b) => a + b, 0),
                    idle: stats[3] + stats[4] // waiting for the disk is not work (same as btop)
                }
                // Average of the last second: a shorter window jumps too much
                const samples = cpuSamples.filter(sample => now.time - sample.time <= 1050)
                const totalDiff = samples.length > 0 ? now.total - samples[0].total : 0
                if (totalDiff > 0 && now.time - lastCpuUpdate >= 480) {
                    cpuUsage = Math.max(0, Math.min(1, 1 - (now.idle - samples[0].idle) / totalDiff))
                    lastCpuUpdate = now.time
                }
                cpuSamples = [...samples, now]
            }

            interval = root.sampleInterval
        }
	}

    Timer {
        interval: root.historyInterval
        running: true
        repeat: true
        onTriggered: root.updateHistories()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            fileCpuinfo.reload()
            fileLoadavg.reload()
            if (fileCpuTemperature.path != "") {
                fileCpuTemperature.reload()
                root.cpuTemperature = Math.round((Number(fileCpuTemperature.text()) || 0) / 1000)
            }

            if (root.cpuModel === "")
                root.cpuModel = (fileCpuinfo.text().match(/^model name\s*: (.+)$/m)?.[1] ?? "").replace(/^AMD |^Intel\(R\) Core\(TM\) | \d+-Core Processor.*$/g, "")

            const clocks = (fileCpuinfo.text().match(/^cpu MHz\s*:.*$/gm) ?? []).map(line => Number(line.split(":")[1]))
            if (clocks.length > 0) {
                root.cpuMaxMHz = Math.max(...clocks)
                root.cpuAverageMHz = clocks.reduce((a, b) => a + b, 0) / clocks.length
            }
            root.loadAverage = fileLoadavg.text().split(" ").slice(0, 3).join("  ")

            const cores = (fileStat.text().match(/^cpu\d+ .+$/gm) ?? []).map(line => {
                const stats = line.split(" ").slice(1, 9).map(Number)
                return { total: stats.reduce((a, b) => a + b, 0), idle: stats[3] + stats[4] }
            })
            if (root.previousCoreStats.length === cores.length) {
                root.cpuCoreUsage = cores.map((core, i) => {
                    const total = core.total - root.previousCoreStats[i].total
                    return total > 0 ? 1 - (core.idle - root.previousCoreStats[i].idle) / total : 0
                })
            }
            root.previousCoreStats = cores
        }
    }

	FileView { id: fileMeminfo; path: "/proc/meminfo" }
    FileView { id: fileStat; path: "/proc/stat" }
    FileView { id: fileCpuinfo; path: "/proc/cpuinfo" }
    FileView { id: fileLoadavg; path: "/proc/loadavg" }
    FileView { id: fileCpuTemperature; path: "" }

    Process { // RAM sticks, from the board's own table (no root needed)
        running: true
        command: ["udevadm", "info", "-q", "property", "-p", "/sys/devices/virtual/dmi/id"]
        stdout: StdioCollector {
            onStreamFinished: {
                const get = name => (this.text.match(new RegExp(`^MEMORY_DEVICE_\\d+_${name}=.+$`, "gm")) ?? []).map(l => l.split("=")[1].trim())
                const parts = get("PART_NUMBER")
                if (parts.length === 0) return
                root.memoryModel = [...new Set(parts)].map(p => `${parts.filter(q => q === p).length}× ${p}`).join(" + ")
                const rate = Number(get("CONFIGURED_SPEED_MTS")[0]) || 0
                if (rate > 0) root.memoryClock = `${Math.round(rate / 2)} MHz` // DDR: two transfers per clock
                root.memorySpeed = `${get("TYPE")[0] ?? ""} · ${get("CONFIGURED_SPEED_MTS")[0] ?? "?"} MT/s`
            }
        }
    }
    Process { // The sensor number can change between boots
        running: true
        command: ["bash", "-c", "for h in /sys/class/hwmon/hwmon*; do case $(<$h/name) in k10temp|zenpower|coretemp) echo $h/temp1_input; break;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: fileCpuTemperature.path = this.text.trim()
        }
    }

    Process {
        id: findCpuMaxFreqProc
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        command: ["bash", "-c", "lscpu | grep 'CPU max MHz' | awk '{print $4}'"]
        running: true
        stdout: StdioCollector {
            id: outputCollector
            onStreamFinished: {
                root.maxAvailableCpuString = (parseFloat(outputCollector.text) / 1000).toFixed(0) + " GHz"
            }
        }
    }

    Process {
        id: gpuProc
        running: true
        command: ["nvidia-smi",
            "--query-gpu=name,utilization.gpu,memory.used,memory.total,temperature.gpu,clocks.gr,clocks.max.gr,clocks.mem,power.draw,power.limit,fan.speed",
            "--format=csv,noheader,nounits", "-lms", "100"]
        stdout: SplitParser {
            onRead: line => {
                const f = line.split(",").map(x => x.trim())
                if (f.length < 11) return
                root.gpuName = f[0]
                root.gpuUsage = (Number(f[1]) || 0) / 100
                root.gpuMemoryUsedMiB = Number(f[2]) || 0
                root.gpuMemoryTotalMiB = Number(f[3]) || 1
                root.gpuTemperature = Math.round(Number(f[4]) || 0)
                root.gpuClockMHz = Number(f[5]) || 0
                root.gpuMaxClockMHz = Number(f[6]) || 0
                root.gpuMemoryClockMHz = Number(f[7]) || 0
                root.gpuPower = Number(f[8]) || 0
                root.gpuPowerLimit = Number(f[9]) || 0
                root.gpuFan = Number(f[10]) || 0
                root.gpuAvailable = true
            }
        }
    }
}
