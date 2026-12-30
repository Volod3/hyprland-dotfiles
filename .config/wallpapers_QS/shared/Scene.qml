import Quickshell
import QtQuick

// Сценка теми в боковій панелі. Рухається з частотою екрана, лише поки панель відкрита.
//   Небо — сонце й місяць там, де вони зараз насправді; клік — порив вітру.   Nothing — світлодіодне табло (годинник, рядок, понг).
//   Неон — місто під дощем: курсор засвічує вікна, клік — блискавка.          Гори — справжня фаза місяця; клік — падаюча зоря.
//   Синтвейв — траса: кермуєш курсором, тримаєш — газ.                       Reflux — монета з гри: клік — підкинути, Femme відповідає.
Item {
    id: s
    property var theme
    property bool live: true
    property string name: ""
    property string greet: ""
    property int pct: -1
    property bool quiet: true                // музика не грає — показати кнопку програвача
    signal music()
    signal sfx(string ev)
    readonly property int st: Skin.style
    readonly property bool led: st === 1
    height: led ? 100 : 96

    SystemClock { id: clk; precision: SystemClock.Minutes }
    readonly property var sun: {             // 50° пн. ш., 30.5° сх. д. — для України вистачає
        const d = clk.date, n = Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 864e5), dec = -0.4093 * Math.cos(2 * Math.PI / 365 * (n + 10)), B = 2 * Math.PI * (n - 81) / 364
        const eq = 9.87 * Math.sin(2 * B) - 7.53 * Math.cos(B) - 1.5 * Math.sin(B), noon = 12 - 30.5 / 15 - d.getTimezoneOffset() / 60 - eq / 60
        const half = Math.acos(Math.max(-1, Math.min(1, -Math.tan(0.8727) * Math.tan(dec)))) * 12 / Math.PI, h = d.getHours() + d.getMinutes() / 60
        const alt = Math.cos((h - noon) / 12 * Math.PI) * Math.cos(dec) * 0.643 + Math.sin(dec) * 0.766, up = h > noon - half && h < noon + half
        const f = v => { v = (v + 24) % 24; return Math.floor(v) + ":" + String(Math.floor(v % 1 * 60)).padStart(2, "0") }
        const night = 24 - 2 * half, az = up ? (h - noon + half) / (2 * half) : ((h - noon - half + 24) % 24) / night
        return { alt: alt, az: az, up: up, note: up ? Tr.t("захід о ") + f(noon + half) : Tr.t("схід о ") + f(noon - half) }
    }
    readonly property real phase: ((clk.date.getTime() / 864e5 - 10962.76) / 29.530588) % 1
    readonly property string moonName: { const p = phase; return p < 0.03 || p > 0.97 ? Tr.t("новий місяць") : p < 0.22 ? Tr.t("молодий місяць") : p < 0.28 ? Tr.t("перша чверть") : p < 0.47 ? Tr.t("місяць росте") : p < 0.53 ? Tr.t("повний місяць") : p < 0.72 ? Tr.t("місяць спадає") : p < 0.78 ? Tr.t("остання чверть") : Tr.t("старий місяць") }
    readonly property string caption: st === 0 ? s.sun.note : st === 3 ? moonName + " · " + Math.round((1 - Math.cos(2 * Math.PI * phase)) * 50) + " %" : st === 4 ? Math.round(88 * gas) + Tr.t(" миль/год") : ""

    property real t: 0
    property real gas: 0.45                  // швидкість траси / вітру
    Behavior on gas { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
    Binding { target: s; property: "gas"; value: ma.pressed ? 1.6 : ma.containsMouse ? 1 : 0.45 }
    property real wind: 0
    FrameAnimation { running: s.live && s.visible && !s.led
        onTriggered: { const dt = Math.min(0.05, frameTime); s.t += dt * (s.st === 4 ? s.gas * 1.5 : s.st === 0 ? 0.55 + s.wind * 7 : 1) } }
    NumberAnimation { id: actA; target: fx; property: "act"; from: 1; to: 0; duration: s.st === 3 ? 1100 : 800 }
    SequentialAnimation { id: gust; NumberAnimation { target: s; property: "wind"; to: 1; duration: 260; easing.type: Easing.OutQuad } NumberAnimation { target: s; property: "wind"; to: 0; duration: 2200; easing.type: Easing.InOutQuad } }
    function poke() {
        if (led) { leds.next(); sfx("tap"); return }
        fx.seed = Math.random(); actA.restart()
        if (st === 0) gust.restart()
        if (st === 5) { if (flip.running) return; coin.heads = Math.random() < 0.5; say.k = 0; flip.restart(); sfx("toy2"); return }
        sfx("toy")
    }

    // ── Nothing ──
    Rectangle {
        visible: s.led; anchors.fill: parent; radius: 22; color: "#000000"; border.width: 1; border.color: "#242424"
        Leds { id: leds; x: 14; y: Math.round((parent.height - height) / 2); width: parent.width - (s.quiet ? 72 : 28); live: s.live && s.led; hot: ma.containsMouse; at: Qt.point(ma.mouseX - x, ma.mouseY - y); pct: s.pct
               line: s.greet + Tr.t(" · ЗАРЯД ") + s.pct + "% · NOTHING (OS) "; onScore: s.sfx("toy2") }
    }
    // ── решта тем ──
    ShaderEffect {
        id: fx
        visible: !s.led; anchors.fill: parent
        property vector2d sz: Qt.vector2d(width, height)
        property real mx: ma.containsMouse ? ma.mouseX : width / 2
        property real my: ma.containsMouse ? ma.mouseY : height / 2
        Behavior on mx { SpringAnimation { spring: 4; damping: 0.5; epsilon: 0.1 } }
        Behavior on my { SpringAnimation { spring: 4; damping: 0.5; epsilon: 0.1 } }
        property vector2d mouse: Qt.vector2d(mx, my)
        property real style: s.st
        property real r: 22
        property real t: s.t
        property real hov: ma.containsMouse ? 1 : 0
        Behavior on hov { NumberAnimation { duration: 320 } }
        property real act: 0
        property real alt: s.sun.alt
        property real az: s.sun.az
        property real ph: s.phase
        property real seed: 0.4
        property color c1: Skin.c1
        property color c2: Skin.c2
        fragmentShader: Qt.resolvedUrl("scene.frag.qsb")
    }
    Text {
        visible: s.caption !== "" && !s.led; x: 16; y: 12; text: s.caption
        color: "#ffffff"; opacity: 0.88; font.family: Skin.head; font.pixelSize: Skin.hx(12); font.weight: Skin.headW; font.features: ({ "tnum": 1 }); style: Text.Raised; styleColor: "#60000000"
    }

    // ── Reflux: монета й портрет з гри (їх завантажує gen_reflux.py; нема — лишається сам бар) ──
    Item {
        visible: s.st === 5; anchors.fill: parent
        readonly property string art: "file://" + Quickshell.env("HOME") + "/.config/wallpapers_QS/bg_parallax_MDRG/assets/parallax_backgrounds/reflux/"
        id: bar
        RoundImage { id: fem; anchors.right: parent.right; anchors.rightMargin: s.quiet ? 50 : 14; anchors.verticalCenter: parent.verticalCenter; width: 72; height: 72; radius: 36; source: bar.art + "femme.png"; visible: s.st === 5
                     property real nod: 0; transform: Rotation { origin.x: 36; origin.y: 72; angle: 7 * Math.sin(fem.nod * 12.57) * (1 - fem.nod) + 1.6 * Math.sin(s.t * 1.7) }
                     NumberAnimation { id: nodA; target: fem; property: "nod"; from: 0; to: 1; duration: 900 } }
        Item {
            id: coin
            property bool heads: true
            property real a: 0                                   // оберти
            width: 58; height: 58; x: 18; y: 19 - 30 * Math.sin(Math.PI * Math.min(1, flip.k))
            Image { anchors.fill: parent; source: bar.art + "coin.png"; sourceSize: Qt.size(116, 116); mipmap: true; smooth: true
                    transform: Scale { origin.x: 29; origin.y: 29; yScale: Math.max(0.06, Math.abs(Math.cos(coin.a))) } }
        }
        NumberAnimation { id: flip; property real k: 1; target: flip; property: "k"; from: 0; to: 1; duration: 950; easing.type: Easing.OutQuad
                          onFinished: { say.text = coin.heads ? Tr.t("Так, darling.") : Tr.t("Ні. Ще чарку?"); sayA.restart(); nodA.restart() } }
        Binding { target: coin; property: "a"; value: flip.k * Math.PI * 7 }
        Text {
            id: say
            property real k: 1
            anchors.left: coin.right; anchors.leftMargin: 14; anchors.right: fem.left; anchors.rightMargin: 10; y: (bar.height - height) / 2 + 6 * (1 - k); opacity: k
            text: Tr.t("Спитай — і підкинь монету"); wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            color: "#fff4f8"; font.family: Skin.head; font.pixelSize: Skin.hx(18); font.weight: Skin.headW; style: Text.Raised; styleColor: "#a0100612"
            NumberAnimation { id: sayA; target: say; property: "k"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
        }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: s.poke() }

    // музика не грає — кнопка відкрити програвач
    Item {
        visible: s.quiet
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: s.led ? 13 : 9; width: 32; height: s.led ? parent.height - 26 : 32
        Rectangle { anchors.fill: parent; radius: 16; color: mu.containsMouse ? s.theme.accent : s.led ? "#1c1c1d" : "#66000000"; Behavior on color { ColorAnimation { duration: 180 } } }
        Glyph { anchors.centerIn: parent; text: "󰝚"; font.pixelSize: 15; color: mu.containsMouse ? s.theme.onAccent : "#ffffff" }
        MouseArea { id: mu; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: s.music() }
    }
}
