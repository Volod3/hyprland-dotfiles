import Quickshell
import QtQuick

// Тема «Зоряні гори»: скляна куля на столі, а в ній сім світів (малює shared/globe.frag).
//   Долина — потягни кулю, і здійметься сніг; утримай — погасити вікна · Багаття — заряд батареї; утримай — підкинути дров
//   Місяць — справжня фаза; коліщатко гортає дні · Зоряні сліди — годинник: дуги ростуть цілу годину, потягни — небо закрутиться
//   Світанок — таймер: сонце сходить рівно за обраний час · Озеро бажань — запитай і утримай · Хребти — музика
Gizmo {
    id: gl
    key: "globe"; shader: Qt.resolvedUrl("globe.frag.qsb"); w: 300; h: 312; hot: [32, 10, 236, 284]
    toys: [ { id: "valley", n: "Долина", h: "потягни — здійметься сніг" }, { id: "fire", n: "Багаття", h: "утримай — підкинути дров" }, { id: "moon", n: "Місяць", h: "коліщатко — дні вперед і назад" },
            { id: "clock", n: "Зоряні сліди", h: "потягни — закрутити небо" }, { id: "timer", n: "Світанок", h: end > 0 ? "утримай — стоп" : "коліщатко — хвилини, утримай — старт" }, { id: "wish", n: "Озеро бажань", h: "запитай і утримай" }, { id: "music", n: "Хребти", h: "утримай — пауза" } ]
    wheel: ["moon"]
    tex: moonTex
    Image { id: moonTex; source: Qt.resolvedUrl("moon.png"); visible: false; smooth: true }
    property real dark: 0
    Behavior on dark { NumberAnimation { duration: 420 } }
    extra: Qt.vector4d(dark, 0, 0, 0)
    property bool off: false
    property string answer: ""
    readonly property var words: ["Так", "Зорі кажуть — так", "Скоро збудеться", "Ще не час", "Ні", "Спитай на світанку", "Довірся собі", "Ризикни"]
    onActed: id => {
        if (id === "valley") { off = !off; dark = off ? 1 : 0; Sh.tool(["sfx", "toy2"]) }
        else if (id === "fire") { flash(); Sh.tool(["sfx", "toy2"]) }
        else if (id === "moon") { back.start(); Sh.tool(["sfx", "toy2"]) }
        else if (id === "clock") { vs += 5; Sh.tool(["sfx", "toy2"]) }
        else if (id === "wish") { answer = ""; flash(); say.restart(); Sh.tool(["sfx", "toy2"]) }
    }
    actMs: 2300
    onWheeled: (id, d) => { if (id === "moon") { back.stop(); dayShift += d } }
    onShaken: e => { if (e > 0.35) Sh.tool(["sfx", "toy"]) }
    onEvent: ev => { if (ev === "toy" || ev === "toy2") return; if (toy === "fire" || toy === "wish") flash(); else shake(ev === "critical" || ev === "error" ? 0.9 : 0.5) }
    onToyChanged: { answer = ""; say.stop(); if (toy !== "moon") dayShift = 0 }
    NumberAnimation { id: back; target: gl; property: "dayShift"; to: 0; duration: 900; easing.type: Easing.InOutCubic }
    Timer { id: say; interval: 1050; onTriggered: { gl.answer = gl.words[Math.floor(Math.random() * gl.words.length)]; Sh.tool(["sfx", "notify"]); hush.restart() } }
    Timer { id: hush; interval: 6000; onTriggered: gl.answer = "" }
    Binding { target: gl; property: "note"; value: gl.toy === "fire" && Stat.hasBat ? "Заряд " + Stat.pct + " %" + (Stat.charging ? " · заряджається" : "") : gl.toy === "moon" ? (Math.abs(gl.dayShift) >= 0.5 ? Qt.formatDate(new Date(gl.now.getTime() + gl.dayShift * 864e5), "d.MM.yyyy") + " · місяць " : "Місяць ") + gl.moonName + " · " + gl.moonPct + " %" : ""
              when: gl.hover && (gl.toy === "fire" || gl.toy === "moon") || gl.toy === "moon" && Math.abs(gl.dayShift) >= 0.5; restoreMode: Binding.RestoreBindingOrValue }

    component Big: Text { color: "#ffffff"; font.family: S.digits; font.features: ({ "tnum": 1 }); style: Text.Raised; styleColor: "#70000818"; horizontalAlignment: Text.AlignHCenter; Behavior on opacity { NumberAnimation { duration: 420 } } }
    Big { x: 30; width: 240; y: 90; text: Qt.formatTime(gl.now, "HH:mm"); font.pixelSize: 48; font.weight: Skin.numW; opacity: gl.toy === "clock" ? 0.96 : 0 }
    Big { x: 30; width: 240; y: 178; text: gl.leftText; font.pixelSize: gl.end > 0 ? 25 : 32; font.weight: Skin.numW; opacity: gl.toy === "timer" ? 0.95 : 0 }
    Text { x: 58; width: 184; y: 84; height: 56; visible: opacity > 0; opacity: gl.answer !== "" ? 1 : 0; property string kept: ""; Connections { target: gl; function onAnswerChanged() { if (gl.answer) ansT.kept = gl.answer } } id: ansT
           text: kept; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; color: "#ffffff"; font.family: S.dot; font.weight: Skin.headW; font.pixelSize: 21; style: Text.Raised; styleColor: "#90000818"
           scale: 0.92 + 0.08 * opacity; Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } } }
}
