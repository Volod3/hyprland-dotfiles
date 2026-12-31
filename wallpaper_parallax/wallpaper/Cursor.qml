import Quickshell
import Quickshell.Io
import QtQuick

// settings.json -> cursor
Item {
    id: root

    required property var cfg
    required property var parallax

    anchors.fill: parent
    z: -1

    readonly property string mode: cfg.mode !== undefined ? cfg.mode : "visible"
    readonly property int hideAfterMs: cfg.hideAfterMs !== undefined ? cfg.hideAfterMs : 3000
    readonly property int instantMs: cfg.instantMs !== undefined ? cfg.instantMs : 60
    readonly property bool debug: cfg.debug === true

    property bool idle: false
    readonly property bool over: hover.hovered
    readonly property bool hideNow: over && (mode === "hidden" || ((mode === "idle" || mode === "instant") && idle))

    HoverHandler { id: hover }

    property bool wanted: false
    property bool applied: false

    function command(on) {
        return ["hyprctl", "eval", "hl.config({ cursor = { invisible = " + (on ? "true" : "false") + " } })"];
    }

    Process {
        id: hypr
        onRunningChanged: if (!running) root.flush()
    }

    function flush() {
        if (hypr.running || wanted === applied) return;
        applied = wanted;
        if (debug) console.log("cursor: invisible =", applied, "(mode " + mode + ", over " + over + ")");
        hypr.command = command(applied);
        hypr.running = true;
    }

    onHideNowChanged: { wanted = hideNow; flush(); }
    onOverChanged: if (debug) console.log("cursor: over wallpaper =", over)
    onIdleChanged: if (debug) console.log("cursor: idle =", idle)
    onModeChanged: wake()

    function wake() {
        idle = false;
        if (mode === "idle" || mode === "instant") idleTimer.restart();
        else idleTimer.stop();
    }

    Connections {
        target: root.parallax
        function onCxChanged() { root.wake(); }
        function onCyChanged() { root.wake(); }
    }

    Timer {
        id: idleTimer
        interval: root.mode === "instant" ? root.instantMs : root.hideAfterMs
        onTriggered: root.idle = true
    }

    Component.onCompleted: wake()
    // give the cursor back, people get nervous without it
    Component.onDestruction: if (wanted || applied) Quickshell.execDetached(command(false))
}
