//@ pragma Env QSG_DISTANCEFIELD_ANTIALIASING=gray
//@ pragma Env QS_NO_RELOAD_POPUP=1
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "settings"
import "sidepanel"

// ═══════════════════════════════════════════════════════════════════
//  nshell — уся оболонка робочого столу в одному процесі:
//  панель, бокова панель, пошук, меню, сповіщення, OSD, знімки екрана, вікна звуку / мережі / системи, буфер, теми, налаштування.
//  Окремо працюють лише шпалери (bg_parallax_MDRG), пет (bg_pet) і екран блокування (bg_lock).
//  Кольори й шрифти — S.qml.  Керування:  tools/nsh <що> [аргументи]
// ═══════════════════════════════════════════════════════════════════
ShellRoot {
    id: root
    // перший значок — у головному потоці: якщо бібліотека значків KDE прокинеться у фоновому (asynchronous), вона лишається
    // напівналаштованою, і частина символьних значків (Telegram у треї) малюється порожньою
    property var iconWarm: Image { source: "image://icon/audio-volume-high"; sourceSize: Qt.size(16, 16) }
    LazyLoader { active: Quickshell.env("NSHELL_NOBAR") !== "1"; Bar {} }
    LazyLoader { active: Quickshell.env("NSHELL_NOBAR") !== "1"; SnowCaps {} }        // після панелі: сніг лежить поверх країв бульбашок
    LazyLoader { active: S.themeId === "nothing" && Quickshell.env("NSHELL_NOBAR") !== "1"; Nothing {} }
    // предмет теми на столі: чарки й бар (Reflux), касета (Синтвейв), літачок (Небо); у Горах — небо-платівка, вона живе в самих шпалерах (bg_parallax_MDRG/wallpaper/SkyDisc.qml); у «Неон Сіті» стіл чистий. Win+I → Теми → «Приколи теми»
    readonly property bool toy: S.user["fx.toy"] !== false && Quickshell.env("NSHELL_NOBAR") !== "1"
    LazyLoader { active: root.toy && S.themeId === "reflux"; Reflux {} }
    LazyLoader { active: root.toy && S.themeId === "synthwave"; Scope { Cassette {} Tv {} } }
    LazyLoader { active: root.toy && S.themeId === "sky"; PaperPlane {} }
    IpcHandler { target: "fx"; function play(ev: string): void { Sh.fx(ev) } }          // tools/sfx повідомляє про подію разом зі звуком
    Guard {}
    Menu {}
    // бокова панель (bg_sidepanel): плитки, обране, повзунки, плеєр, підсвітка й пошук програм поруч
    SidePanel {
        id: side
        settle: Sh.settle
        guarded: Sh.guarded; keep: Sh.keep
        onOpenChanged: if (open) Sh.open("dash"); else if (Sh.active === "dash") Sh.close()
    }
    Connections { target: Sh; function onActiveChanged() { side.open = Sh.active === "dash" } }
    Binding { target: Sh; property: "dashSpan"; value: side.open ? (side.isRight ? -side.spanW : side.spanW) : 0 }
    Launcher {}
    Notifs {}
    Osd {}
    Popups {}
    Clipboard {}
    Themes {}
    Shot {}

    // ── налаштування: створюються при відкритті, після закриття звільняють пам'ять ──
    property bool setOpen: false
    property int setPage: 4
    property string setFind: ""
    function settings(page, find) {
        if (page < 0 && setOpen) { setOpen = false; return }
        if (page >= 0) { setPage = page; if (setL.item) { setL.item.find = ""; setL.item.page = page; setL.item.find = find } }
        setFind = page >= 0 ? find : ""
        Sh.opened("settings"); Sh.close()
        setOpen = true
    }
    Connections { target: Sh; function onSettings(page, find) { root.settings(page, find) } }
    onSetOpenChanged: if (!setOpen) setKeep.restart()
    Timer { id: setKeep; interval: 45000; onTriggered: gcT.start() }      // вікно налаштувань тримає ~100 МБ — закрите вивантажуємо
    Timer { id: gcT; interval: 1500; onTriggered: gc() }
    LazyLoader {
        id: setL
        activeAsync: root.setOpen || setKeep.running
        Settings { shown: root.setOpen; page: root.setPage; find: root.setFind; onCloseReq: { root.setOpen = false; Sh.hiddenAt = Date.now() } onPageChanged: root.setPage = page }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.settings(-1, "") }
        function open(): void { if (!root.setOpen) root.settings(-1, "") }
        function openPage(index: int): void { root.settings(index, "") }
        function find(index: int, label: string): void { root.settings(index, label) }      // відкрити й підсвітити пункт
        function closeWindow(): void { root.setOpen = false }
        function isOpen(): bool { return root.setOpen }
    }
    IpcHandler { target: "launcher"; function toggle(): void { Sh.toggle("launcher") } }
    IpcHandler { target: "menu"; function arch(): void { Sh.archMenu(10) } function power(): void { Sh.powerModes(10) } }
}
