import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Shapes

// Тема «Зоряні гори»: справжні сузір'я на небі. Наведи — проступають лінії й назва; клік — падає зоря (і задумай бажання).
// Кожна подія системи — теж падуча зоря. Справжня фаза Місяця — праворуч.
Scope {
    id: st
    // координати в частках поля сузір'я 0…1, далі — яскравість; лінії — пари номерів
    readonly property var sky: [
        { n: "Велика Ведмедиця", x: 0.045, y: 0.13, w: 300, h: 150, s: [[.02, .10, 1], [.20, .06, 1], [.36, .20, 1], [.52, .32, .7], [.60, .66, .9], [.92, .72, 1], [.95, .30, 1]], l: [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 3] },
        { n: "Кассіопея", x: 0.245, y: 0.075, w: 170, h: 90, s: [[.03, .20, .8], [.25, .75, .9], [.50, .40, 1], [.72, .90, 1], [.97, .25, 1]], l: [0, 1, 1, 2, 2, 3, 3, 4] },
        { n: "Оріон", x: 0.80, y: 0.30, w: 150, h: 210, s: [[.18, .10, 1], [.78, .16, .9], [.42, .46, .9], [.53, .49, 1], [.64, .52, .9], [.28, .92, .8], [.86, .88, 1], [.48, .02, .5]], l: [0, 2, 1, 4, 2, 3, 3, 4, 2, 5, 4, 6, 0, 1, 0, 7, 7, 1, 5, 6] },
        { n: "Лебідь", x: 0.655, y: 0.085, w: 210, h: 130, s: [[.04, .22, 1], [.30, .42, .9], [.62, .66, .6], [.96, .92, .8], [.42, .04, .8], [.18, .86, .8]], l: [0, 1, 1, 2, 2, 3, 1, 4, 1, 5] },
        { n: "Ліра", x: 0.56, y: 0.05, w: 70, h: 90, s: [[.25, .06, 1], [.50, .30, .6], [.20, .46, .6], [.62, .92, .7], [.90, .72, .7]], l: [0, 1, 0, 2, 1, 2, 2, 3, 3, 4, 4, 1] } ]
    function wish() { fall.go(Math.random() * 0.6 + 0.3, Math.random() * 0.18 + 0.05) }
    Connections { target: Sh; function onFx(ev) { if (ev !== "toy" && win.live) st.wish() } }
    PanelWindow {
        id: win
        screen: Sh.screens[0]; color: "transparent"; exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom; WlrLayershell.namespace: "nshell-toy"
        anchors { top: true; left: true; right: true }
        implicitHeight: Math.round((screen ? screen.height : 1080) * 0.56)
        readonly property var mon: Hyprland.monitors.values.find(m => screen && m.name === screen.name) || null
        readonly property bool covered: !!mon && !!mon.activeWorkspace && mon.activeWorkspace.toplevels.values.length > 0
        readonly property bool live: !covered && Stat.profile !== "power-saver"
        readonly property real k: Math.max(0.6, Math.min(1.6, width / 1920))
        mask: Region { regions: hits.instances }
        Variants { id: hits; model: st.sky; Region { required property var modelData; x: win.width * modelData.x; y: win.height / 0.56 * modelData.y; width: modelData.w * win.k; height: modelData.h * win.k } }
        Repeater {
            model: st.sky
            Item {
                id: co
                required property var modelData
                x: win.width * modelData.x; y: win.height / 0.56 * modelData.y; width: modelData.w * win.k; height: modelData.h * win.k
                property real glow: ma.containsMouse ? 1 : 0
                Behavior on glow { NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }
                Repeater { model: co.modelData.l.length / 2
                    Rectangle {
                        required property int index
                        readonly property var a: co.modelData.s[co.modelData.l[index * 2]]
                        readonly property var b: co.modelData.s[co.modelData.l[index * 2 + 1]]
                        readonly property real dx: (b[0] - a[0]) * co.width
                        readonly property real dy: (b[1] - a[1]) * co.height
                        x: a[0] * co.width; y: a[1] * co.height - 0.6; height: 1.2; transformOrigin: Item.Left; rotation: Math.atan2(dy, dx) * 180 / Math.PI; antialiasing: true
                        width: Math.hypot(dx, dy) * Math.max(0, Math.min(1, co.glow * 1.8 - index * 0.8 / (co.modelData.l.length / 2))); color: S.a(S.accent, 0.55)
                    } }
                Repeater { model: co.modelData.s
                    Item { required property var modelData; x: modelData[0] * co.width; y: modelData[1] * co.height
                        Rectangle { anchors.centerIn: parent; width: 13 * parent.modelData[2]; height: width; radius: width / 2; color: S.a(S.accent, 0.10 + 0.24 * co.glow) }
                        Rectangle { anchors.centerIn: parent; width: (2.4 + 1.7 * parent.modelData[2]) * (1 + 0.35 * co.glow); height: width; radius: width / 2; color: "#ffffff"; opacity: 0.62 + 0.38 * co.glow } } }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height + 6; text: co.modelData.n; opacity: co.glow; font.pixelSize: 12; font.letterSpacing: 1; color: S.a(S.text, 0.9); style: Text.Outline; styleColor: "#60000000" }
                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: { Sh.tool(["sfx", "toy2"]); st.wish() } onEntered: Sh.tool(["sfx", "toy"]) }
            }
        }
        Item {                                  // падуча зоря
            id: fall
            property real t: 1
            property real sx: 0; property real sy: 0; property real dir: 1
            function go(x, y) { sx = x * win.width; sy = y * win.height; dir = x > 0.5 ? -1 : 1; fa.restart() }
            visible: t < 1; x: sx + dir * t * win.width * 0.30; y: sy + t * win.height * 0.42; rotation: Math.atan2(win.height * 0.42, dir * win.width * 0.30) * 180 / Math.PI
            NumberAnimation { id: fa; target: fall; property: "t"; from: 0; to: 1; duration: 950; easing.type: Easing.OutSine }
            Rectangle { x: -width; y: -1; width: 190 * Math.sin(Math.PI * Math.min(1, fall.t * 1.15)); height: 2.2; radius: 1.1; antialiasing: true; opacity: 1 - fall.t * fall.t
                        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: "#00ffffff" } GradientStop { position: 1; color: "#ffffff" } } }
            Rectangle { x: -3; y: -3; width: 6; height: 6; radius: 3; color: "#ffffff"; opacity: 1 - fall.t * fall.t }
        }
    }
}
