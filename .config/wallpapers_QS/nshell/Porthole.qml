import QtQuick

// Тема «Небо»: ілюмінатор літака (малює shared/port.frag). Небо — за справжнім сонцем і місяцем.
//   Політ — потягни, літак накрениться; утримай — опустити шторку · Годинник · Повітряна куля — заряд · Дощ — води по склу; утримай — блискавка · Рейс — таймер · Хмари — музика
Gizmo {
    id: po
    key: "porthole"; shader: Qt.resolvedUrl("port.frag.qsb"); w: 260; h: 312; defDx: -196; hot: [22, 18, 216, 280]
    toys: [ { id: "flight", n: "Політ", h: "потягни — крен, утримай — шторка" }, { id: "clock", n: "Годинник", h: sun.note }, { id: "battery", n: "Повітряна куля", h: "утримай — підігріти" },
            { id: "rain", n: "Дощ", h: "води по склу, утримай — блискавка" }, { id: "timer", n: "Рейс", h: end > 0 ? "утримай — скасувати" : "коліщатко — хвилини, утримай — виліт" }, { id: "music", n: "Хмари", h: "утримай — пауза" } ]
    tex: moonTex
    Image { id: moonTex; source: Qt.resolvedUrl("moon.png"); visible: false; smooth: true }
    property bool shut: false
    property real shade: shut ? 1 : 0
    Behavior on shade { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
    extra: Qt.vector4d(shade, 0, 0, 0)
    actMs: toy === "rain" ? 900 : 1900
    onActed: id => { if (id === "flight") { shut = !shut; Sh.tool(["sfx", "toy2"]) } else if (id === "clock") go(1); else { flash(); Sh.tool(["sfx", "toy2"]) } }
    onToyChanged: shut = false
    onEvent: ev => { if (ev === "toy" || ev === "toy2" || ev === "volume") return; vt += (Math.random() < 0.5 ? -1 : 1) * 45; if (toy === "rain" || toy === "battery") flash() }
    Binding { target: po; property: "note"; value: Stat.hasBat ? "Заряд " + Stat.pct + " %" + (Stat.charging ? " · заряджається" : "") : ""; when: po.hover && po.toy === "battery"; restoreMode: Binding.RestoreBindingOrValue }
    component Big: Text { x: 30; width: 200; horizontalAlignment: Text.AlignHCenter; color: "#ffffff"; font.family: S.digits; font.weight: Skin.numW; font.features: ({ "tnum": 1 }); style: Text.Outline; styleColor: "#48103058"; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: 380 } } }
    Big { y: 92; text: Qt.formatTime(po.now, "HH:mm"); font.pixelSize: 50; opacity: po.toy === "clock" ? 1 : 0 }
    Big { y: 152; text: po.now.toLocaleDateString(Qt.locale("uk_UA"), "ddd, d MMMM"); font.pixelSize: 14; opacity: po.toy === "clock" ? 0.95 : 0 }
    Big { y: 212; text: po.leftText; font.pixelSize: 34; opacity: po.toy === "timer" ? 1 : 0 }
}
