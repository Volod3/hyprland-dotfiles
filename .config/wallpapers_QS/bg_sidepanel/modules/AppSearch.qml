import QtQuick
import QtQuick.Effects

// Пошук і запуск програм (відкривається разом з боковою панеллю).
// Друкуй — фільтр; ↑ ↓ — вибір; Enter — запустити; ☆ — додати в «Обране» панелі; Esc — закрити.
Rectangle {
    id: box

    required property var theme
    property var apps: []                 // з tools/apps.py
    property var favIds: []
    signal launch(var app)
    signal toggleFav(string id)
    signal closeRequested()

    radius: 28
    property var backdrop: null
    property point at
    property bool shine: false
    color: "transparent"
    Liquid { backdrop: box.backdrop; at: box.at; shine: box.shine; tint: box.theme.bg; r: 28; band: 26; bend: 50; glow: Qt.rgba(box.theme.accent.r, box.theme.accent.g, box.theme.accent.b, 0.3) }
    Cascade { id: cs }
    function cascade() { cs.run(list.contentItem, 26, 16) }

    function reset() {
        search.text = ""
        list.currentIndex = 0
        list.positionViewAtBeginning()
        search.forceActiveFocus()
    }

    // назва важливіша за опис: спершу ті, що починаються з запиту, потім — що містять його в назві
    readonly property var filtered: {
        const q = search.text.trim().toLowerCase()
        if (!q.length) return apps
        const words = q.split(/\s+/)
        const scored = []
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            const name = (a.name + " " + (a.name_native || "")).toLowerCase()
            const hay = name + " " + (a.comment || "").toLowerCase() + " "
                + (a.keywords || []).join(" ").toLowerCase() + " " + (a.exec || "").toLowerCase()
                + " " + (a.categories || []).join(" ").toLowerCase()
            if (!words.every(w => hay.indexOf(w) >= 0)) continue
            const s = name.startsWith(q) ? 0 : (name.indexOf(q) >= 0 ? 1 : 2)
            scored.push({ s: s, a: a })
        }
        scored.sort((x, y) => x.s - y.s)
        return scored.map(x => x.a)
    }

    // ── поле пошуку ──
    Rectangle {
        id: field
        x: 14; y: 14
        width: parent.width - 28
        height: 46
        radius: 16
        color: box.theme.tile
        Glass { rim: 0.6; lens: 7; glow: search.activeFocus ? Qt.rgba(box.theme.accent.r, box.theme.accent.g, box.theme.accent.b, 0.8) : "transparent" }

        Glyph {
            id: lens
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            text: "󰍉"
            font.family: box.theme.iconFont
            font.pixelSize: 18
            color: box.theme.subtext
        }
        TextInput {
            id: search
            anchors.left: lens.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            color: box.theme.text
            font.family: box.theme.textFont
            font.pixelSize: Skin.px(15)
            selectByMouse: true
            focus: true
            onTextChanged: list.currentIndex = 0
            Keys.onEscapePressed: box.closeRequested()
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onTabPressed: list.incrementCurrentIndex()
            Keys.onReturnPressed: if (box.filtered.length) box.launch(box.filtered[Math.max(0, list.currentIndex)])
            Keys.onEnterPressed: if (box.filtered.length) box.launch(box.filtered[Math.max(0, list.currentIndex)])
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !search.text.length
                text: Tr.t("Пошук програм…")
                font: search.font
                color: box.theme.subtext
            }
        }
    }

    Text {
        id: countLabel
        x: 22; y: field.y + field.height + 10
        text: search.text.length ? (Tr.t("Знайдено: ") + box.filtered.length) : (Tr.t("Усі програми · ") + box.apps.length)
        font.family: box.theme.textFont
        font.pixelSize: Skin.px(11)
        color: box.theme.subtext
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 22
        y: countLabel.y
        text: Tr.t("☆ — в обране панелі")
        font.family: box.theme.textFont
        font.pixelSize: Skin.px(11)
        color: box.theme.subtext
    }

    // ── літери для швидкого гортання (лише коли нічого не шукаєш) ──
    readonly property var letters: {
        if (search.text.length) return []
        const out = []
        const seen = ({})
        for (let i = 0; i < filtered.length; i++) {
            let c = (filtered[i].name || "?").charAt(0).toUpperCase()
            if (!/[A-ZА-ЯЁІЇЄҐ]/.test(c)) c = "#"
            if (!seen[c]) { seen[c] = true; out.push({ l: c, i: i }) }
        }
        return out
    }
    property string railLetter: ""

    // ── список ──
    ListView {
        id: list
        x: 14                                        // рівно під полем пошуку
        y: countLabel.y + countLabel.height + 8
        width: parent.width - 36                     // праворуч лише смуга прокрутки (букви прибрано)
        height: parent.height - y - 12
        clip: true
        model: box.filtered
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 120
        currentIndex: 0

        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool isFav: box.favIds.indexOf(modelData.id) >= 0
            readonly property bool current: ListView.isCurrentItem
            width: list.width
            height: 54
            radius: 16
            // вибір клавіатурою — яскравіше, наведення мишею — ледь помітно (і не прокручує список)
            color: current ? box.theme.tileHover : (rma.containsMouse ? box.theme.tile : "transparent")
            Behavior on color { ColorAnimation { duration: 160 } }
            Glass { visible: row.current && Skin.style !== 1; rim: 0.45; lens: 6 }

            MouseArea {
                id: rma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: box.launch(row.modelData)
            }

            Image {
                id: ic
                layer.enabled: Skin.style === 1 && !rma.containsMouse; layer.effect: MultiEffect { saturation: -1; brightness: 0.05 }      // Nothing: значки сірі, колір — під курсором
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 32; height: 32
                sourceSize: Qt.size(64, 64)
                source: row.modelData.icon ? "file://" + row.modelData.icon : ""
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                property real hop: 1
                readonly property bool hot: rma.containsMouse || row.current
                onHotChanged: if (hot) hopA.restart()
                NumberAnimation { id: hopA; target: ic; property: "hop"; from: 0; to: 1; duration: 560 }
                rotation: hop >= 1 ? 0 : 8 * Math.sin(hop * 12.566) * (1 - hop)
                scale: rma.pressed ? 0.88 : rma.containsMouse ? 1.08 : 1
                Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2 } }
            }
            Text {
                visible: ic.status !== Image.Ready
                anchors.centerIn: ic
                text: row.modelData.name.charAt(0)
                font.pixelSize: 18; font.weight: Font.DemiBold
                color: box.theme.accent
            }
            Column {
                x: 56
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 56 - 48
                spacing: 1
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: row.modelData.name
                    font.family: box.theme.textFont
                    font.pixelSize: Skin.px(14)
                    font.weight: Font.DemiBold
                    color: box.theme.text
                }
                Text {
                    width: parent.width
                    visible: text.length > 0
                    elide: Text.ElideRight
                    text: row.modelData.comment || ""
                    font.family: box.theme.textFont
                    font.pixelSize: Skin.px(11)
                    color: box.theme.subtext
                }
            }
            // ☆ / ★ — в обране
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 34; radius: 12
                color: sma.containsMouse ? box.theme.tile : "transparent"
                visible: row.isFav || rma.containsMouse || sma.containsMouse
                Text {
                    anchors.centerIn: parent
                    text: row.isFav ? "★" : "☆"
                    font.pixelSize: 18
                    color: row.isFav ? box.theme.accent : box.theme.subtext
                }
                MouseArea {
                    id: sma
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: box.toggleFav(row.modelData.id)
                }
            }
        }
    }
    ScrollPad { flick: list; color: box.theme.text; accent: box.theme.accent }

    Item {
        id: rail
        visible: false                               // алфавітний покажчик прибрано — є смуга прокрутки
        x: parent.width - 30
        y: list.y
        width: 24
        height: list.height
        readonly property real step: height / Math.max(1, box.letters.length)

        Rectangle { anchors.fill: parent; radius: 12; color: railMa.pressed || railMa.containsMouse ? box.theme.tile : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } } }
        Repeater {
            model: box.letters
            Text {
                required property var modelData
                required property int index
                x: 0; width: rail.width
                y: index * rail.step + (rail.step - height) / 2
                horizontalAlignment: Text.AlignHCenter
                text: modelData.l
                font.pixelSize: Math.min(11, rail.step * 0.8)
                font.bold: box.railLetter === modelData.l
                color: box.railLetter === modelData.l ? box.theme.accent : box.theme.subtext
            }
        }
        MouseArea {
            id: railMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function jump(my) {
                const k = Math.max(0, Math.min(box.letters.length - 1, Math.floor(my / rail.step)))
                const it = box.letters[k]
                box.railLetter = it.l
                list.positionViewAtIndex(it.i, ListView.Beginning)
                list.currentIndex = it.i
            }
            onPressed: (m) => jump(m.y)
            onPositionChanged: (m) => { if (pressed) jump(m.y) }
            onReleased: hideLetter.restart()
        }
        Timer { id: hideLetter; interval: 700; onTriggered: box.railLetter = "" }
    }

    // велика буква посередині під час гортання
    Rectangle {
        anchors.centerIn: list
        width: 76; height: 76; radius: 22
        color: box.theme.accent
        opacity: box.railLetter.length ? 0.92 : 0
        scale: box.railLetter.length ? 1 : 0.8
        Behavior on opacity { NumberAnimation { duration: 160 } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
        Text { anchors.centerIn: parent; text: box.railLetter; font.pixelSize: 38; font.weight: Font.DemiBold; color: box.theme.onAccent }
    }
}
