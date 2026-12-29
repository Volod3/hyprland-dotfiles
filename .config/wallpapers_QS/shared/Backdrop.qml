import Quickshell
import Quickshell.Wayland
import QtQuick

// Знімок тла під вікном для заломлення (Liquid.qml): один кадр у момент відкриття, поки картка ще невидима.
//   Backdrop { id: bd; screen: win.screen; active: win.visible }   →  bd.ready, bd.src
Item {
    id: b
    property var screen: null
    property bool active: false
    property var settle: null              // функція: скільки мс почекати, поки зникне попереднє вікно (щоб не потрапило в знімок)
    property bool go: false
    Timer { id: wt; onTriggered: b.go = true }
    function arm() { const w = settle ? settle() : 0; if (w > 0) { wt.interval = w; wt.restart() } else go = true }
    Component.onCompleted: if (active) Qt.callLater(arm)
    readonly property bool shot: go && active && sc.hasContent
    property bool late: false              // знімка нема (заборонено / збій) — відкриваємось без заломлення
    // розігрів: знімок уже є, а картка ще невидима (прозорість 0.01) — три кадри на завантаження літер, іконок і шейдерів,
    // щоб рух почався рівно й без стрибка. Вміст має малюватися, поки warm.
    readonly property bool warm: shot || (active && late)
    property bool ready: false
    onWarmChanged: if (!warm) ready = false
    FrameAnimation { property int n: 0; property real tm: 0; running: b.warm && !b.ready; onRunningChanged: { n = 0; tm = 0 } onTriggered: { n++; tm += frameTime; if (n >= 4 || (n > 1 && tm > 0.15)) b.ready = true } }
    readonly property alias src: tex
    readonly property size size: screen ? Qt.size(screen.width, screen.height) : Qt.size(1920, 1080)
    onActiveChanged: if (!active) { late = false; go = false; wt.stop() } else Qt.callLater(arm)
    Timer { interval: 140; running: b.go; onTriggered: b.late = true }
    visible: true; opacity: 0; enabled: false
    ScreencopyView { id: sc; width: b.size.width; height: b.size.height; captureSource: b.active && b.go ? b.screen : null; live: false; paintCursor: false; visible: b.active }
    ShaderEffectSource { id: tex; width: 1; height: 1; sourceItem: b.active ? sc : null; hideSource: true; live: true; mipmap: true; smooth: true; textureSize: Qt.size(b.size.width / 2, b.size.height / 2) }
}
