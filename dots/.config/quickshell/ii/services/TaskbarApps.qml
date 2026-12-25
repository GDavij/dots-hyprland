pragma Singleton

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Wayland

Singleton {
    id: root

    function isPinned(appId) {
        return Config.options.dock.pinnedApps.some(id => id.toLowerCase() === appId.toLowerCase());
    }

    function togglePin(appId) {
        if (root.isPinned(appId)) {
            Config.options.dock.pinnedApps = Config.options.dock.pinnedApps.filter(id => id.toLowerCase() !== appId.toLowerCase())
        } else {
            Config.options.dock.pinnedApps = Config.options.dock.pinnedApps.concat([appId])
        }
    }

    // Puts an app at a pinned position, pinning it if needed
    function placePinned(appId, index) {
        const same = id => id.toLowerCase() === appId.toLowerCase();
        const current = Array.from(Config.options.dock.pinnedApps);
        const order = current.filter(id => !same(id));
        order.splice(index, 0, current.find(same) ?? appId);
        if (order.join("\n") !== current.join("\n"))
            Config.options.dock.pinnedApps = order;
    }

    // Apps that were clicked and have no window yet: [{ id, windows, until }]
    property list<var> launching: []
    property string flyingApp: "" // Its icon is on the way from the drawer to the dock
    signal flightRequested(string appId, string icon, string screenName, real x, real y)

    function windowsOf(appId) {
        const id = appId.toLowerCase();
        return ToplevelManager.toplevels.values.filter(t => t.appId.toLowerCase() === id || DesktopEntries.heuristicLookup(t.appId)?.id.toLowerCase() === id).length;
    }

    function isLaunching(appId) {
        return root.launching.some(l => l.id === appId.toLowerCase());
    }

    function markLaunching(appId) {
        const id = appId.toLowerCase();
        const windows = root.windowsOf(id);
        // An app that is already open may just show its window again, so wait less for it
        const until = Date.now() + (windows > 0 ? 3000 : 25000);
        root.launching = root.launching.filter(l => l.id !== id).concat([{ id: id, windows: windows, until: until }]);
    }

    function checkLaunching() {
        const left = root.launching.filter(l => Date.now() < l.until && root.windowsOf(l.id) <= l.windows);
        if (left.length !== root.launching.length)
            root.launching = left;
    }

    Timer {
        interval: 250
        repeat: true
        running: root.launching.length > 0
        onTriggered: root.checkLaunching()
    }

    property list<var> apps: {
        var map = new Map();

        // Pinned apps
        const pinnedApps = Config.options?.dock.pinnedApps ?? [];
        for (const appId of pinnedApps) {
            if (!map.has(appId.toLowerCase())) map.set(appId.toLowerCase(), ({
                pinned: true,
                toplevels: []
            }));
        }

        // Separator
        if (pinnedApps.length > 0) {
            map.set("SEPARATOR", { pinned: false, toplevels: [] });
        }

        // Ignored apps
        const ignoredRegexStrings = Config.options?.dock.ignoredAppRegexes ?? [];
        const ignoredRegexes = ignoredRegexStrings.map(pattern => new RegExp(pattern, "i"));
        // Open windows
        for (const toplevel of ToplevelManager.toplevels.values) {
            if (ignoredRegexes.some(re => re.test(toplevel.appId))) continue;
            // A window can carry another name than its shortcut (Obsidian: md.obsidian.Obsidian); keep both in one icon
            let key = toplevel.appId.toLowerCase();
            if (!map.has(key)) {
                const entryId = DesktopEntries.heuristicLookup(toplevel.appId)?.id.toLowerCase();
                if (entryId && (map.has(entryId) || root.launching.some(l => l.id === entryId)))
                    key = entryId;
            }
            if (!map.has(key)) map.set(key, ({
                pinned: false,
                toplevels: []
            }));
            map.get(key).toplevels.push(toplevel);
        }

        // Clicked apps get their place at once, before their window opens
        for (const l of root.launching) {
            if (!map.has(l.id)) map.set(l.id, ({
                pinned: false,
                toplevels: []
            }));
        }

        var values = [];

        for (const [key, value] of map) {
            values.push(appEntryComp.createObject(null, { appId: key, toplevels: value.toplevels, pinned: value.pinned }));
        }

        return values;
    }

    component TaskbarAppEntry: QtObject {
        id: wrapper
        required property string appId
        required property list<var> toplevels
        required property bool pinned
    }
    Component {
        id: appEntryComp
        TaskbarAppEntry {}
    }
}
