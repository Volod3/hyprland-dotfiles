import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower
import QtQuick
import "wallpaper"

// Запуск шпалер:  qs -p /шлях/до/shell.qml
// Структура:      shell.qml + settings.json + assets/ — у корені;
//                 wallpaper/ — шпалери та їхні модулі

ShellRoot {
    id: shell

    // ===== НАЛАШТУВАННЯ (settings.json) =====
    // У файлі можна писати коментарі (// та /* */) і ставити кому після останнього елемента.
    // Якщо після збереження в JSON помилка — шпалери лишаються з попередніми налаштуваннями,
    // а в консоль пишеться, що саме не так (раніше від однієї помилки падало все).
    FileView {
        id: settingsFile
        path: Quickshell.shellPath("settings.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoadFailed: err => console.warn("settings.json: не вдалося прочитати файл:", err)
    }

    property var lastGoodCfg: ({})
    readonly property var cfg: {
        const parsed = shell.parseJsonc(settingsFile.text());
        return parsed !== null ? parsed : shell.lastGoodCfg;
    }
    onCfgChanged: lastGoodCfg = cfg

    // JSON з коментарями та зайвими комами -> об'єкт (або null, якщо помилка)
    function parseJsonc(text) {
        const s = String(text || "");
        if (s.trim() === "") return null;

        // 1) прибрати коментарі (але не чіпати те, що всередині "рядків")
        let a = "";
        for (let i = 0; i < s.length; i++) {
            const c = s[i];
            if (c === '"') {
                let j = i + 1;
                while (j < s.length && s[j] !== '"') j += (s[j] === "\\") ? 2 : 1;
                a += s.slice(i, j + 1);
                i = j;
            } else if (c === "/" && s[i + 1] === "/") {
                while (i + 1 < s.length && s[i + 1] !== "\n") i++;
            } else if (c === "/" && s[i + 1] === "*") {
                const e = s.indexOf("*/", i + 2);
                i = e < 0 ? s.length : e + 1;
            } else {
                a += c;
            }
        }

        // 2) прибрати кому перед } або ]
        let b = "";
        for (let i = 0; i < a.length; i++) {
            const c = a[i];
            if (c === '"') {
                let j = i + 1;
                while (j < a.length && a[j] !== '"') j += (a[j] === "\\") ? 2 : 1;
                b += a.slice(i, j + 1);
                i = j;
            } else if (c === ",") {
                let j = i + 1;
                while (j < a.length && /\s/.test(a[j])) j++;
                if (a[j] !== "}" && a[j] !== "]") b += c;
            } else {
                b += c;
            }
        }

        try {
            const obj = JSON.parse(b);
            if (obj === null || typeof obj !== "object" || Array.isArray(obj)) {
                console.warn("settings.json: усередині має бути об'єкт { ... }");
                return null;
            }
            return obj;
        } catch (e) {
            console.warn("settings.json: помилка в JSON, лишаю попередні налаштування —", e.message || e);
            return null;
        }
    }

    // секція налаштувань (якщо її нема — порожній об'єкт, а не падіння)
    function section(name) {
        const s = cfg[name];
        return (s !== null && typeof s === "object" && !Array.isArray(s)) ? s : ({});
    }
    // модуль увімкнений, якщо секція є і в ній не "enabled": false
    function isOn(name) {
        const s = cfg[name];
        return s !== null && typeof s === "object" && s.enabled !== false;
    }

    // ===== ПОЗИЦІЯ КУРСОРА (один процес на всі екрани) =====
    // Раніше кожен екран запускав свій нескінченний цикл hyprctl; тепер він один.
    // Якщо hyprctl впаде (наприклад, перезапуск Hyprland) — цикл перезапуститься.
    property real cursorX: 0
    property real cursorY: 0
    readonly property int cursorPollMs: Math.max(5, Number(section("parallax").pollMs) || 33)

    // ===== ЧИ ВИДНО ШПАЛЕРИ (Coverage.qml): під вікнами / у повноекранному — пауза анімацій =====
    FileView {
        id: userSettings
        path: Quickshell.env("HOME") + "/.config/hypr/user-settings.json"
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property bool wallPause: {
        try { return JSON.parse(userSettings.text() || "{}")["perf.wall_pause"] !== false } catch (e) { return true }
    }
    readonly property bool toy: { try { return JSON.parse(userSettings.text() || "{}")["fx.toy"] !== false } catch (e) { return true } }
    Coverage { id: cover; pauseCovered: shell.wallPause }
    // сніг за вікнами (видно в проміжках): never — падає завжди; battery — замирає від батареї; always — замирає завжди.
    // На весь екран (F11) сніг зупиняється завжди — його тоді не видно.
    readonly property string snowBehind: {
        try { return JSON.parse(userSettings.text() || "{}")["perf.snow_behind"] || "never" } catch (e) { return "never" }
    }
    function snowPaused(name) {
        if (cover.isFullscreen(name)) return true
        const pauseHere = snowBehind === "always" || (snowBehind === "battery" && UPower.onBattery)
        return pauseHere && cover.isHidden(name)
    }
    // ===== ВІДКРИТЕ ВІКНО ОБОЛОНКИ (бокова панель, меню, пошук, налаштування) =====
    // Кожен кадр снігу змушує Hyprland заново розмивати тло під склом. Поки вікно відкрите, сніг за ним іде ~24 кадри/с,
    // а весь запас відеочіпа дістається самому вікну — тому воно їде з повною частотою екрана.
    property int panes: 0
    property bool busy: false
    onPanesChanged: if (panes > 0) { calm.stop(); busy = true } else calm.restart()
    Timer { id: calm; interval: 350; onTriggered: shell.busy = false }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name !== "openlayer" && e.name !== "closelayer") return
            const n = String(e.data)
            if (n !== "glass" && n !== "glass-side" && n !== "nshell") return
            shell.panes = e.name === "openlayer" ? shell.panes + 1 : Math.max(0, shell.panes - 1)
        }
    }
    // курсор опитуємо лише тоді, коли шпалери хоч десь видно (раніше — 30 разів/с завжди)
    readonly property bool cursorPaused: cover.allHidden
    Socket {
        id: curSock
        path: Hyprland.requestSocketPath
        onConnectedChanged: if (connected) { write("cursorpos"); flush() }
        parser: SplitParser {
            splitMarker: ""
            onRead: d => {
                curSock.connected = false      // закрити першими — інакше кожне опитування лишає попередження в журналі
                const p = d.split(",")
                const x = parseFloat(p[0]), y = parseFloat(p[1])
                if (isFinite(x) && isFinite(y)) { if (x !== shell.cursorX) shell.cursorX = x; if (y !== shell.cursorY) shell.cursorY = y }
            }
        }
    }
    // курсор стоїть — питаємо рідко; рушив — знову щокадру паралаксу
    property int still: 0
    onCursorXChanged: still = 0
    onCursorYChanged: still = 0
    Timer { interval: shell.still > 45 ? 160 : shell.cursorPollMs; repeat: true; running: !shell.cursorPaused; onTriggered: { if (shell.still <= 45) shell.still++; curSock.connected = false; curSock.connected = true } }

    // ===== ЗИМОВИЙ РЕЖИМ: стан + щогодинна перевірка «чи вже зима» (авто: грудень–лютий) =====
    ThemeColors { id: tcw }
    Timer {
        interval: 3600000; repeat: true; running: true; triggeredOnStart: true
        onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/winter", "apply"])
    }

    // ===== СНІГ — окреме прозоре вікно над шпалерами, позаду вікон (шар Bottom), кліки проходять крізь.
    //       Окремо від шпалер, щоб кожен кадр перемальовувались лише сніжинки, а не вся сцена паралаксу.
    Variants {
        model: tcw.winter ? Quickshell.screens : []
        PanelWindow {
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "winter-snow"
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region {}
            Snowfall { anchors.fill: parent; active: tcw.winter; amount: tcw.snow; drift: false; paused: shell.snowPaused(modelData.name); slow: cover.isCovered(modelData.name) || shell.busy }
            // сніг на вікнах і замет унизу — у nshell/SnowCaps.qml (накопичується, згрібається мишкою)
        }
    }

    // ===== ВІКНО НА КОЖЕН ЕКРАН =====
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData

            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "parallax-wallpaper"
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"

            // ===== МОДУЛІ ШПАЛЕР =====
            Parallax {
                id: par
                paused: cover.isHidden(panel.modelData.name)
                busy: shell.busy
                cfg: shell.section("parallax")
                win: panel
                cx: shell.cursorX
                cy: shell.cursorY

                // «Зоряні гори»: небо можна крутити, як платівку (Win+I → Теми → «Предмет теми на столі»)
                ModuleLoader {
                    isOn: shell.toy && par.layers.length > 0 && String(par.layers[0].file).includes("/mountains/")
                    delegate: SkyDisc { parallax: par }
                }

                ModuleLoader {
                    isOn: shell.isOn("visualizer")
                    delegate: Visualizer { cfg: shell.section("visualizer"); parallax: par }
                }

                ModuleLoader {
                    isOn: shell.isOn("clock")
                    delegate: Clock { cfg: shell.section("clock"); parallax: par }
                }

                ModuleLoader {
                    isOn: shell.isOn("player")
                    delegate: Player { cfg: shell.section("player"); parallax: par }
                }

                ModuleLoader {
                    isOn: shell.isOn("widgets")
                    delegate: Widgets { cfg: shell.section("widgets"); parallax: par }
                }

                ModuleLoader {
                    isOn: shell.isOn("cursor")
                    delegate: Cursor { cfg: shell.section("cursor"); parallax: par }
                }
            }
        }
    }
}
