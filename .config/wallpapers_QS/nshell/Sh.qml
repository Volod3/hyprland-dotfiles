pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// Стан оболонки: яке вікно відкрите. Одночасно — лише одне.
Singleton {
    id: sh
    property string active: ""             // "" | dash | launcher | notifs | menu
    property string lastClosed: ""
    property double lastClosedAt: 0
    property bool dnd: false
    property int unread: 0
    property int total: 0
    property bool usb: false
    property var menuItems: []
    property string menuTitle: ""
    property real menuX: 8
    property string launcherText: ""
    signal popup(string name)              // вікна Popups.qml: audio, net, bt, sys, cal, dev, power
    signal settings(int page, string find) // page -1 — просто відкрити / закрити
    signal clipboard()
    // ── клік поза вікнами (Guard.qml) ──
    property string popupMode: ""
    property bool clipShown: false
    property bool kittyShown: false
    readonly property bool busy: active !== "" || popupMode !== "" || clipShown || kittyShown
    property real dashSpan: 0              // відкрита бокова панель: скільки px від краю вона займає (праворуч — з мінусом)
    readonly property bool keep: !Stat.fullscreen      // тримати закриті вікна напоготові
    property bool guarded: false           // шар уже на екрані — вікна з'являються над ним
    function dismiss() { close(); opened("") }
    signal opened(string who)              // відкрилося вікно who — решта має закритися
    signal themes()

    // клік по кнопці, що відкрила вікно, спершу закриває його через захоплення фокуса — не відкривати одразу знову
    function bounced(n) { return lastClosed === n && Date.now() - lastClosedAt < 300 }
    property double hiddenAt: 0            // коли востаннє почало зникати якесь вікно
    function settle() { return Math.max(0, 190 - (Date.now() - hiddenAt)) }
    onActiveChanged: { if (active !== "") opened("sheet"); if (_was !== "") hiddenAt = Date.now(); _was = active }
    property string _was: ""
    function close() { if (active !== "") { lastClosed = active; lastClosedAt = Date.now(); active = "" } }
    function open(n) { active = n }
    function toggle(n) { if (active === n) close(); else if (!bounced(n)) active = n }
    function menu(id, title, items, x) {
        if (active === "menu" && menuTitle === title) { close(); return }
        if (bounced("menu") && menuTitle === title) return
        menuTitle = title; menuItems = items; menuX = x === undefined ? 8 : x; active = "menu"
    }
    signal fx(string ev)                   // подія системи — предмет теми на неї реагує
    signal glyph(string ev)                // … блимнути під подію без звуку
    signal glyphLevel(real v)              // тема Nothing: смуга світла показує рівень 0…1
    signal shot(string mode)               // знімок екрана: region | screen | window
    function run(cmd) { Quickshell.execDetached(["setsid", "-f", "sh", "-c", cmd]) }
    function tool(args) { Quickshell.execDetached([S.tools + "/" + args[0]].concat(args.slice(1))) }

    // NSHELL_SCREEN=ім’я — показувати все лише на цьому моніторі (для перевірки)
    readonly property string only: Quickshell.env("NSHELL_SCREEN") || ""
    readonly property var screens: only ? Quickshell.screens.filter(x => x.name === only) : Quickshell.screens
    readonly property var screen: {
        if (only) return screens[0]
        const m = Hyprland.focusedMonitor
        for (const x of Quickshell.screens) if (m && x.name === m.name) return x
        return Quickshell.screens[0]
    }

    // ── меню, спільні для панелі, лаунчера й клавіш ──
    property string profile: ""
    function powerModes(x) {
        const set = id => () => sh.tool(["../bg_popups/popctl", "profile", id])
        menu("modes", Tr.t("Режим живлення"), [
            { icon: "󰓅", text: Tr.t("Продуктивність"), on: profile === "performance", act: set("performance") },
            { icon: "󰾅", text: Tr.t("Баланс"), on: profile === "balanced", act: set("balanced") },
            { icon: "󰌪", text: Tr.t("Економія"), on: profile === "power-saver", act: set("power-saver") },
            { sep: true },
            { icon: "󰂄", text: Tr.t("Зарядити до 100% один раз"), act: () => sh.tool(["powerd", "full-once"]) },
            { icon: "󰊴", text: Tr.t("Ігровий режим"), act: () => sh.tool(["gamemode", "toggle"]) },
            { icon: "󰒓", text: Tr.t("Живлення та сон…"), act: () => sh.settings(4, "") }
        ], x)
    }
    function archMenu(x) {
        menu("arch", Distro.name, [
            { icon: "󰀻", text: Tr.t("Програми"), key: "Win+Space", act: () => sh.open("launcher") },
            { icon: "󰒓", text: Tr.t("Налаштування"), key: "Win+I", act: () => sh.settings(-1, "") },
            { icon: "󰏘", text: Tr.t("Теми"), key: "Pause", act: () => sh.themes() },
            { icon: "󰅌", text: Tr.t("Буфер обміну"), key: "Win+V", act: () => sh.clipboard() },
            { icon: "󰄀", text: Tr.t("Знімок області"), key: "Win+Shift+S", act: () => sh.shot("region") },
            { icon: "󰄨", text: Tr.t("Система й процеси"), act: () => sh.popup("sys") },
            { sep: true },
            { icon: "󰌾", text: Tr.t("Заблокувати"), key: "Win+L", act: () => sh.run("sleep 0.25; \"" + S.tools + "/lock\"") },
            { icon: "󰤄", text: Tr.t("Сон"), act: () => sh.run("systemctl suspend") },
            { icon: "󰐥", text: Tr.t("Вимкнення…"), key: "Win+M", act: () => sh.popup("power") }
        ], x)
    }
}
