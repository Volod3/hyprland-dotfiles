import QtQuick
// Спільне меню (ПКМ / СКМ по лого, режими живлення, згорнуті вікна): стрілки, Enter, Esc
Sheet {
    name: "menu"; side: "left"; w: 310; pad: 10; posX: Sh.menuX
    body: Component {
        Column {
            id: c
            property int sel: -1
            focus: true
            function step(d) {
                const l = Sh.menuItems; let i = sel
                for (let k = 0; k < l.length; k++) { i = (i + d + l.length) % l.length; if (!l[i].sep) break }
                sel = i
            }
            function pick(i) { const it = Sh.menuItems[i]; if (!it || it.sep) return; Sh.close(); if (it.act) it.act() }
            Component.onCompleted: forceActiveFocus()
            Keys.onPressed: e => {
                e.accepted = true
                if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) step(1)
                else if (e.key === Qt.Key_Up) step(-1)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) pick(sel)
                else e.accepted = false
            }
            Dot { x: 12; height: 32; text: Sh.menuTitle; font.pixelSize: S.hpx(21) }
            Repeater {
                model: Sh.menuItems
                MenuRow {
                    required property var modelData
                    required property int index
                    sep: !!modelData.sep; icon: modelData.icon || ""; text: modelData.text || ""; hint: modelData.key || ""; on: !!modelData.on
                    sel: c.sel === index
                    onEntered: c.sel = index
                    onClicked: c.pick(index)
                }
            }
        }
    }
}
