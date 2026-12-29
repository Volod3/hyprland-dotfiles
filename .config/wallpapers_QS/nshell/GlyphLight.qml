import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Тема Nothing: світло Glyph по краях екрана. Блимає в такт звуку (sounds/nothing/glyph.json, пише tools/themes/sfx_gen.py),
//  а на гучність / яскравість довга смуга показує рівень, як індикатор на спинці телефона.
//  Вікна існують лише поки світло горить; миші не чіпають.   qs … ipc call glyph play notify
// ═══════════════════════════════════════════════════════════════════
Scope {
    id: g
    readonly property bool on: S.user["nothing.lights"] !== false
    readonly property var mon: Hyprland.focusedMonitor
    readonly property bool full: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.hasFullscreen
    // оригінальні звуки (tools/themes/sfx_nothing.py) мають власну партитуру світла
    FileView { id: go_; path: S.qs + "/sounds/original/nothing/glyph.json"; blockLoading: true; printErrors: false }
    FileView { id: gf; path: S.qs + "/sounds/nothing/glyph.json"; blockLoading: true; printErrors: false }
    readonly property var book: { for (const f of [go_, gf]) try { return JSON.parse(f.text()) } catch (e) {} return ({}) }

    property var z: [0, 0, 0, 0, 0]
    property real level: -1
    property real lvl: 0                    // яскравість режиму «рівень»
    property var seq: null
    property double t0: 0
    readonly property bool lit: seq !== null || lvl > 0.01

    function play(ev) {
        if (!on || full || !book[ev]) return
        seq = book[ev]; t0 = Date.now(); step.start()
    }
    function meter(v) { if (!on || full) return; level = Math.max(0, Math.min(1, v)); fadeA.stop(); lvl = 1; hold.restart() }
    Behavior on level { enabled: g.lvl > 0.5; NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }
    Timer { id: hold; interval: 1100; onTriggered: fadeA.restart() }
    NumberAnimation { id: fadeA; target: g; property: "lvl"; to: 0; duration: 450; easing.type: Easing.InOutQuad; onFinished: g.level = -1 }
    FrameAnimation {                       // партитура записана 30 разів на секунду — між записами світло перетікає з частотою екрана
        id: step
        running: false
        onTriggered: {
            const f = (Date.now() - g.t0) / 33.34, i = Math.floor(f), w = f - i
            if (!g.seq || i >= g.seq.length) { g.z = [0, 0, 0, 0, 0]; g.seq = null; stop(); return }
            const a = g.seq[i], b = g.seq[Math.min(i + 1, g.seq.length - 1)]
            g.z = a.map((v, k) => (v + (b[k] - v) * w) / 100)
        }
    }
    component Side: PanelWindow {
        id: sw
        property bool rightSide: false
        screen: Sh.screen; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay; WlrLayershell.namespace: "glass-light"
        anchors { left: !rightSide; right: rightSide }
        implicitWidth: 120; implicitHeight: Math.round((screen ? screen.height : 1080) * 0.62)
        mask: Region {}
        ShaderEffect {
            anchors.fill: parent
            property vector2d sz: Qt.vector2d(width, height)
            property vector4d zone: { const k = g.z, s = sw.rightSide ? k[3] : k[2]
                                   return Qt.vector4d(Math.max(k[0], g.lvl * 0.25), Math.max(k[1], g.lvl), s, Math.max(k[4], g.lvl * 0.5)) }
            property real level: g.lvl > 0.01 ? g.level : -1
            property real flip: sw.rightSide ? 1 : 0
            property color tint: "#ffffff"
            property color mark: S.red
            fragmentShader: Qt.resolvedUrl("glyph.frag.qsb")
        }
    }
    LazyLoader { active: g.lit; Side {} }
    LazyLoader { active: g.lit; Side { rightSide: true } }
}
