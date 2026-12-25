pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Caps Lock state, read from the keyboard LEDs (found again after a reconnect).
 */
Singleton {
    id: root
    property bool active: false

    Process {
        running: true
        command: ["bash", "-c", `
            shopt -s nullglob
            exec {idle}<> <(:)
            last=
            while :; do
                now=0
                for led in /sys/class/leds/*::capslock/brightness; do
                    { read -r value < "$led"; } 2>/dev/null && [[ $value != 0 ]] && now=1
                done
                [[ $now != "$last" ]] && { echo "$now" || exit; last=$now; }
                read -r -t 0.3 -u "$idle"
            done
        `]
        stdout: SplitParser {
            onRead: line => root.active = line === "1"
        }
    }
}
