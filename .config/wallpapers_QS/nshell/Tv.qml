import QtQuick

// Тема «Синтвейв»: кінескопний телевізорчик над касетою (малює shared/crt.frag, написи — звідси, вже з рядками й сяйвом екрана).
//   Траса — гра: веди авто курсором, об'їжджай зустрічних (сама їде, коли не чіпаєш) · Годинник · Батарея · Еквалайзер · Таймер: сонце сідає за обраний час
Gizmo {
    id: tv
    key: "tv"; shader: Qt.resolvedUrl("crt.frag.qsb"); w: 316; h: 250; defDy: -248; hot: [8, 40, 300, 196]
    toys: [ { id: "road", n: Tr.t("Нічна траса"), h: Tr.t("веди авто курсором") }, { id: "clock", n: Tr.t("Годинник"), h: "" }, { id: "battery", n: Tr.t("Батарея"), h: "" }, { id: "music", n: Tr.t("Еквалайзер"), h: Tr.t("утримай — пауза") }, { id: "timer", n: Tr.t("Захід сонця"), h: end > 0 ? Tr.t("утримай — стоп") : Tr.t("коліщатко — хвилини, утримай — старт") } ]
    actMs: 700
    property real car: 0; property real pos: 0; property real speed: 0.5; property real km: 0; property int best: 0
    property var a: [-1, 0.3]; property var b: [1, -0.25]                     // смуга (−1 0 1), глибина 0…1
    extra: Qt.vector4d(car, speed, 0, pos); extra2: Qt.vector4d(a[0], a[1], b[0], b[1])
    function lane() { return Math.floor(Math.random() * 3) - 1 }
    onStep: dt => {
        if (toy !== "road") return
        const play = hover; speed += ((play ? Math.min(1.15, 0.62 + km * 0.012) : 0.45) - speed) * Math.min(1, dt * 1.5); pos += dt * speed * 2.6; km += dt * speed
        const mv = o => { const y = o[1] + dt * speed * 0.62; return y > 1.05 ? [lane(), -0.15 - Math.random() * 0.35] : [o[0], y] }; let p = mv(a), q = mv(b)
        if (Math.abs(p[1] - q[1]) < 0.30 && p[0] !== q[0] && Math.max(p[1], q[1]) < 0.1) { if (p[1] < q[1]) p = [p[0], q[1] - 0.45]; else q = [q[0], p[1] - 0.45] }
        a = p; b = q
        let to = play ? Math.max(-1.05, Math.min(1.05, (mouseX - 134) / 78)) : car
        if (!play) { const d = [p, q].filter(o => o[1] > 0.25 && o[1] < 0.99).sort((x, y) => y[1] - x[1])[0]; if (d && Math.abs(d[0] - car) < 0.75) to = d[0] === 0 ? (car >= 0 ? 1 : -1) : 0 }
        car += (to - car) * Math.min(1, dt * (play ? 9 : 3.2))
        for (const o of [p, q]) if (o[1] > 0.86 && o[1] < 0.97 && Math.abs(o[0] - car) < 0.56) { if (play) { best = Math.max(best, Math.floor(km * 10)); flash(); Sh.tool(["sfx", "toy2"]) } km = 0; speed = 0.2; a = [lane(), -0.2]; b = [lane(), -0.7]; break }
    }
    tex: ses
    items: [
        Item {
            id: ui; width: 220; height: 164
            component L: Text { color: "#fff4ff"; font.family: S.digits; font.features: ({ "tnum": 1 }); width: 220; horizontalAlignment: Text.AlignHCenter }
            readonly property string toy: tv.k < 0.5 ? tv.toys[tv.was].id : tv.toy
            L { visible: ui.toy === "road"; x: 18; y: 12; horizontalAlignment: Text.AlignLeft; text: Math.floor(tv.km * 10) + Tr.t(" м"); font.pixelSize: 17 }
            L { visible: ui.toy === "road" && tv.best > 0; x: -16; y: 12; horizontalAlignment: Text.AlignRight; text: Tr.t("рекорд ") + tv.best; font.pixelSize: 14; font.family: S.sans; font.weight: Font.DemiBold; color: "#a5f7ff" }
            L { visible: ui.toy === "clock"; y: 46; text: Qt.formatTime(tv.now, "HH:mm"); font.pixelSize: 58 }
            L { visible: ui.toy === "clock"; y: 116; text: tv.now.toLocaleDateString(Tr.locale, "dddd, d MMMM"); font.pixelSize: 16; font.family: S.sans; font.weight: Font.DemiBold; color: "#a5f7ff" }
            L { visible: ui.toy === "battery"; y: 14; text: Stat.hasBat ? Stat.pct + " %" : Tr.t("мережа"); font.pixelSize: 24 }
            L { visible: ui.toy === "battery"; y: 128; text: Stat.charging ? Tr.t("заряджається") : Stat.ac ? Tr.t("від мережі") : Tr.t("від батареї"); font.pixelSize: 16; font.family: S.sans; font.weight: Font.DemiBold; color: "#a5f7ff" }
            L { visible: ui.toy === "music"; x: 16; width: 188; y: 134; text: Stat.player && Stat.player.trackTitle ? Stat.player.trackTitle : Tr.t("тиша"); textFormat: Text.PlainText; elide: Text.ElideRight; font.pixelSize: 16; font.family: S.sans; font.weight: Font.DemiBold; color: "#ffd9f2" }
            L { visible: ui.toy === "timer"; y: 100; text: tv.leftText; font.pixelSize: 38 }
        },
        ShaderEffectSource { id: ses; sourceItem: ui; hideSource: true; visible: false; textureSize: Qt.size(440, 328); live: tv.live }
    ]
}
