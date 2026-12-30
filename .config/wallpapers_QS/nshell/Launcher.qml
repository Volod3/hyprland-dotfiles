import Quickshell
import Quickshell.Io
import QtQuick

// ═══════════════════════════════════════════════════════════════════
//  Пошук (Win+Space): програми, налаштування, дії, калькулятор, відкриті вікна.
//  =2*3 або просто приклад — порахувати;  ?запит — шукати в інтернеті;  >команда — виконати
//  ↑↓ вибір · Enter відкрити · Tab обране
// ═══════════════════════════════════════════════════════════════════
Sheet {
    name: "launcher"; side: "center"; w: 620; topGap: 150; pad: 14
    body: Component {
        Column {
            id: l
            spacing: 10
            property int sel: 0
            FileView { id: idx; path: S.home + "/.config/quickshell-settings/index.json"; blockLoading: true; printErrors: false }
            readonly property var settings: { try { return JSON.parse(idx.text()).map(x => ({ n: x.n, id: x.t, t: Tr.t(x.t), p: x.p.map(s => Tr.t(s)).join(" · "), h: x.h.map(s => Tr.t(s)).join(" ") })) } catch (e) { return [] } }      // покажчик українською — перекладаємо тут
            readonly property var actions: [
                { t: Tr.t("Заблокувати екран"), i: "󰌾", k: Tr.t("lock блокування"), f: () => Sh.run("sleep 0.2; \"" + S.tools + "/lock\"") },
                { t: Tr.t("Сон"), i: "󰤄", k: "sleep suspend", f: () => Sh.run("systemctl suspend") },
                { t: Tr.t("Меню вимкнення"), i: "󰐥", k: Tr.t("вимкнути перезапустити вийти poweroff reboot shutdown logout"), f: () => Sh.popup("power") },
                { t: Tr.t("Теми"), i: "󰏘", k: Tr.t("themes шпалери"), f: () => Sh.themes() },
                { t: Tr.t("Буфер обміну"), i: "󰅌", k: "clipboard", f: () => Sh.clipboard() },
                { t: Tr.t("Режим живлення"), i: "󰓅", k: Tr.t("економія баланс продуктивність power"), f: () => Sh.powerModes(10) },
                { t: Tr.t("Не турбувати"), i: "󰂛", k: Tr.t("dnd сповіщення"), f: () => Sh.dnd = !Sh.dnd },
                { t: Tr.t("Знімок області"), i: "󰄀", k: Tr.t("screenshot скріншот"), f: () => Sh.shot("region") },
                { t: Tr.t("Піпетка — колір з екрана"), i: "󰈊", k: "color picker", f: () => Sh.run("sleep 0.3; hyprpicker -a") },
                { t: Tr.t("Система й процеси"), i: "󰄨", k: Tr.t("диспетчер процесор пам'ять"), f: () => Sh.popup("sys") },
                { t: Tr.t("Мережа"), i: "󰛳", k: Tr.t("wifi інтернет"), f: () => Sh.popup("net") },
                { t: "Bluetooth", i: "󰂯", k: Tr.t("блютуз навушники"), f: () => Sh.popup("bt") },
                { t: Tr.t("Звук"), i: "󰕾", k: Tr.t("гучність мікрофон audio"), f: () => Sh.popup("audio") }
            ]
            // оцінка збігу: початок назви > початок слова > усередині > літери по порядку
            function score(q, s) {
                s = String(s || "").toLowerCase()
                const i = s.indexOf(q)
                if (i === 0) return 100 - Math.min(20, s.length / 4)
                if (i > 0) return /[\s\-_.(«]/.test(s[i - 1]) ? 80 : 55
                if (q.length < 3) return 0
                let p = -1, gaps = 0
                for (const c of q) { const n = s.indexOf(c, p + 1); if (n < 0) return 0; if (p >= 0) gaps += n - p - 1; p = n }
                return gaps < 6 ? 30 - gaps * 2 : 0
            }
            function calc(q) {
                const e = q.replace(/^=/, "").replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/").replace(/\^/g, "**").trim()
                if (!/^[\d\s+\-*/().%]+$/.test(e) || !/\d/.test(e) || (q[0] !== "=" && !/[+\-*/%]\s*[\d(]/.test(e))) return null
                try { const v = Function("return (" + e + ")")(); return isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : null } catch (x) { return null }
            }
            readonly property var results: {
                const raw = inp.text.trim(), q = raw.toLowerCase(), out = []
                if (raw[0] === ">" && raw.length > 1) return [{ kind: Tr.t("Команда"), t: raw.slice(1).trim(), i: "󰆍", f: () => Sh.run(raw.slice(1)) }]
                const web = s => ({ kind: Tr.t("Інтернет"), t: Tr.t("Шукати «") + s + Tr.t("»"), i: "󰖟", f: () => Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(s)]) })
                if (raw[0] === "?" && raw.length > 1) return [web(raw.slice(1).trim())]
                if (!q) {
                    const fav = Apps.favs, rest = Apps.list.filter(e => fav.indexOf(e) < 0 && Apps.usage[Apps.key(e)]).sort((a, b) => Apps.usage[Apps.key(b)] - Apps.usage[Apps.key(a)])
                    const more = fav.length + rest.length < 8 ? Apps.list.filter(e => fav.indexOf(e) < 0 && rest.indexOf(e) < 0) : []
                    return fav.concat(rest, more).slice(0, 8).map(e => ({ kind: "", t: Apps.name(e), s: Apps.about(e), app: e }))
                }
                const c = l.calc(raw)
                if (c !== null) out.push({ kind: Tr.t("Копіювати"), t: c, s: raw, i: "󰃬", w: 999, f: () => Quickshell.execDetached(["wl-copy", c]) })
                for (const e of Apps.list) {
                    const w = Math.max(score(q, e.name), score(q, Apps.name(e)), score(q, e.genericName) * 0.7, score(q, Apps.key(e)) * 0.8, score(q, (e.keywords || []).join(" ")) * 0.6)
                    if (w > 0) out.push({ kind: "", t: Apps.name(e), s: Apps.about(e), app: e, w: w + Math.min(15, (Apps.usage[Apps.key(e)] || 0) * 2) + 5 })
                }
                for (const a of actions) { const w = Math.max(score(q, a.t), score(q, a.k) * 0.8); if (w > 25) out.push(Object.assign({ kind: Tr.t("Дія"), w: w }, a)) }
                if (q.length > 1) for (const x of settings) {
                    const w = Math.max(score(q, x.t), score(q, x.h) * 0.6)
                    if (w > 30) out.push({ kind: Tr.t("Налаштування"), t: x.t, s: x.p, i: "󰒓", w: w * 0.8, f: () => Sh.settings(x.n, x.id) })
                }
                out.sort((a, b) => b.w - a.w)
                const r = out.slice(0, 8)
                if (r.length < 8) r.push(web(raw))
                return r
            }
            onResultsChanged: sel = 0
            function go(r) { if (!r) return; if (r.app) Apps.launch(r.app); else { Sh.close(); r.f() } }

            Rectangle {
                width: parent.width; height: 52; radius: 26; color: S.card
                Glass { rim: 0.4; lens: 7 }
                Ic { x: 18; height: parent.height; text: "󰍉"; font.pixelSize: 19; color: S.sub }
                TextInput {
                    id: inp
                    anchors.fill: parent; anchors.leftMargin: 52; anchors.rightMargin: 18
                    verticalAlignment: TextInput.AlignVCenter; clip: true; focus: true
                    color: S.text; font.family: S.sans; font.pixelSize: S.px(17); selectionColor: S.accent; selectedTextColor: S.onAccent
                    Component.onCompleted: forceActiveFocus()
                    Dot { visible: !inp.text; height: parent.height; text: Tr.t("Програми, налаштування, 2+2, ?пошук"); color: S.sub; font.pixelSize: S.hpx(20) }
                    Keys.onPressed: e => {
                        const n = l.results.length
                        e.accepted = true
                        if (e.key === Qt.Key_Down || (e.key === Qt.Key_N && e.modifiers & Qt.ControlModifier)) l.sel = (l.sel + 1) % n
                        else if (e.key === Qt.Key_Up || (e.key === Qt.Key_P && e.modifiers & Qt.ControlModifier)) l.sel = (l.sel + n - 1) % n
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) l.go(l.results[l.sel])
                        else if (e.key === Qt.Key_Tab) { const r = l.results[l.sel]; if (r && r.app) Apps.toggleFav(r.app) }
                        else e.accepted = false
                    }
                }
            }
            Item {
              width: parent.width; height: 8 * 52            // стала висота — вікно не стрибає, поки друкуєш
              Rectangle {                                    // виділення одне на всіх і перетікає між рядками
                visible: l.results.length > 0
                width: parent.width; height: 52; radius: 16; color: S.cardHi
                y: l.sel * 52
                Behavior on y { SpringAnimation { spring: 5.5; damping: 0.42; epsilon: 0.2 } }
                Glass { rim: 0.45; lens: 5 }
                Rectangle { x: 5; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 22; radius: 2; color: S.accent }
              }
              Column {
                id: rows
                width: parent.width; height: parent.height
                Cascade { id: rcs }
                Component.onCompleted: rcs.run(rows, 32, 18)
                Repeater {
                    model: l.results
                    Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool on: l.sel === index
                        width: parent.width; height: 52; radius: 16
                        color: "transparent"
                        Image { visible: !!row.modelData.app; x: 18; anchors.verticalCenter: parent.verticalCenter; width: 30; height: 30; sourceSize: Qt.size(60, 60); asynchronous: true
                                source: row.modelData.app ? Quickshell.iconPath(row.modelData.app.icon, "application-x-executable") : ""
                                scale: row.on ? 1.12 : 1; Behavior on scale { SpringAnimation { spring: 5; damping: 0.24; epsilon: 0.004 } } }
                        Ic { visible: !row.modelData.app; x: 18; width: 30; height: parent.height; text: row.modelData.i || ""; font.pixelSize: 20 }
                        Column {
                            x: 62; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 62 - 130; spacing: 1
                            T { width: parent.width; text: row.modelData.t; font.pixelSize: S.px(14); font.weight: Font.DemiBold }
                            T { width: parent.width; visible: text !== ""; text: row.modelData.s || ""; color: S.sub; font.pixelSize: S.px(11) }
                        }
                        Dot { anchors.right: parent.right; anchors.rightMargin: 16; height: parent.height; text: row.modelData.kind; color: S.sub; font.pixelSize: S.hpx(16) }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onPositionChanged: l.sel = row.index; onClicked: l.go(row.modelData) }
                        Ic {
                            visible: !!row.modelData.app && (row.on || Apps.isFav(row.modelData.app))
                            anchors.right: parent.right; width: 48; height: parent.height
                            text: row.modelData.app && Apps.isFav(row.modelData.app) ? "󰓎" : "󰓒"; color: S.sub
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Apps.toggleFav(row.modelData.app) }
                        }
                    }
                }
            }
            }
        }
    }
}
