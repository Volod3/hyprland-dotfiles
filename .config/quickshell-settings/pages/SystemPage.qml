import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Розділ «Про систему»: залізо та версії (hyprctl version, uname, /proc).
Item {
    id: page

    property var bridge

    property var rowsModel: [
        { "icon": "\uf108", "label": "Модель", "value": page.info("model") },
        { "icon": "\uf2db", "label": "Процесор", "value": page.info("cpu"),
          "sub": page.info("cores", 0) + " потоків" },
        { "icon": "\uf26c", "label": "Відео", "value": page.info("gpu") },
        { "icon": "\uf233", "label": "Hyprland", "value": page.info("hyprland") },
        { "icon": "\uf17c", "label": "Ядро", "value": page.info("kernel") },
        { "icon": "\uf109", "label": "Екран", "value": (page.bridge && page.bridge.sysinfo
              && page.bridge.sysinfo.monitors) ? page.bridge.sysinfo.monitors.join(" · ") : "—" }
    ]

    function info(key, fallback) {
        var v = bridge && bridge.sysinfo ? bridge.sysinfo[key] : undefined;
        return (v === undefined || v === null || v === "") ? (fallback === undefined ? "—" : fallback) : v;
    }

    Component.onCompleted: if (bridge) bridge.refreshInfo()

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0

        Repeater {
            model: page.rowsModel

            Item {
                required property int index
                readonly property var modelData: page.rowsModel[index] !== undefined
                    ? page.rowsModel[index]
                    : ({ "icon": "", "label": "", "value": "—", "sub": "" })
                width: parent.width
                height: 52

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: Theme.strokeSoft
                    opacity: 0.6
                }

                Text {
                    id: rowIcon
                    width: 22; horizontalAlignment: Text.AlignHCenter
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(modelData.icon)
                    color: Theme.accent
                    opacity: 0.75
                    font.family: Theme.icon
                    font.pixelSize: Theme.px(13)
                }

                Text {
                    id: rowLabel
                    anchors.left: rowIcon.right
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 110
                    text: String(modelData.label)
                    color: Theme.textDim
                    font.family: Theme.mono
                    font.pixelSize: Theme.px(13)
                }

                Text {
                    anchors.left: rowLabel.right
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: (modelData.sub !== undefined && modelData.sub !== "")
                        ? String(modelData.value) + "   ·   " + String(modelData.sub)
                        : String(modelData.value)
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: Theme.px(13)
                    elide: Text.ElideRight
                }
            }
        }

        // --------------------------------------------------------- RAM ----
        Item {
            width: parent.width
            height: 60

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.strokeSoft
                opacity: 0.6
            }

            Text {
                id: ramIcon
                    width: 22; horizontalAlignment: Text.AlignHCenter
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf4bc"
                color: Theme.accent
                opacity: 0.75
                font.family: Theme.icon
                font.pixelSize: Theme.px(13)
            }

            Text {
                id: ramLabel
                anchors.left: ramIcon.right
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 110
                text: "Пам'ять"
                color: Theme.textDim
                font.family: Theme.mono
                font.pixelSize: Theme.px(13)
            }

            Text {
                anchors.left: ramLabel.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 14
                text: page.info("ram_used_gib", 0) + " / " + page.info("ram_total_gib", 0)
                      + " GiB  ·  " + page.info("ram_percent", 0) + "%"
                color: Theme.text
                font.family: Theme.mono
                font.pixelSize: Theme.px(13)
            }

            Rectangle {
                anchors.left: ramLabel.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                height: 4
                radius: 2
                color: Qt.rgba(0.35, 0.45, 0.65, 0.25)

                Rectangle {
                    width: parent.width * Math.min(1, page.info("ram_percent", 0) / 100)
                    height: parent.height
                    radius: 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.accentDeep }
                        GradientStop { position: 1.0; color: Theme.accent }
                    }
                }
            }
        }
    }

    // ── скинути ВСЕ до заводських ──
    Rectangle {
        id: factory
        property int stage: 0            // 0 — кнопка; 1 — «точно?»; 2 — скидаю; 3 — готово
        property string backup: ""
        anchors.left: parent.left; anchors.right: parent.right
        anchors.bottom: parent.bottom; anchors.bottomMargin: 22
        height: 74; radius: Theme.radius
        color: stage === 1 ? Qt.rgba(1, 0.45, 0.55, 0.10) : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.05)
        border.width: 1; border.color: stage === 1 ? Qt.rgba(1, 0.55, 0.65, 0.55) : Theme.strokeSoft
        Behavior on color { ColorAnimation { duration: 160 } }
        Column {
            anchors.left: parent.left; anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - fBtn.width - 48
            spacing: 3
            Text { font.family: Theme.mono; text: "Скинути всі налаштування до заводських"; color: Theme.text; font.pixelSize: Theme.px(13); font.weight: Font.DemiBold }
            Text { font.family: Theme.mono;
                width: parent.width; wrapMode: Text.WordWrap; color: Theme.textMute; font.pixelSize: Theme.px(13)
                text: factory.stage === 3 ? "Готово. Резервна копія попередніх налаштувань: " + factory.backup
                    : factory.stage === 1 ? "Усі сторінки, «Оформлення», зимовий режим, звуки, кнопки миші, тема — як після встановлення. Резервна копія зробиться сама."
                    : "живлення, екран, клавіатура, миша, вікна, звук, теми, оформлення… Спарені пристрої й файли не чіпаються"
            }
        }
        Btn {
            id: fBtn
            anchors.right: parent.right; anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            text: factory.stage === 1 ? "Так, скинути все" : factory.stage === 2 ? "Скидаю…" : "Скинути все"
            icon: "\uf0e2"
            danger: factory.stage === 1
            enabled: factory.stage !== 2
            onClicked: {
                if (factory.stage !== 1) { factory.stage = 1; fDisarm.restart(); return }
                factory.stage = 2
                fProc.running = true
            }
        }
        Timer { id: fDisarm; interval: 6000; onTriggered: if (factory.stage === 1) factory.stage = 0 }
        Process {
            id: fProc
            command: [Quickshell.env("HOME") + "/.config/quickshell-settings/bin/usettings", "reset-all"]
            stdout: StdioCollector {
                onStreamFinished: { try { factory.backup = JSON.parse(text).backup || "" } catch (e) {} ; factory.stage = 3 }
            }
        }
    }

    Text {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        text: "Дані: /proc/cpuinfo, /proc/meminfo, /sys/…/dmi, lspci, hyprctl version, uname"
        color: Theme.textMute
        font.family: Theme.mono
        font.pixelSize: Theme.px(9)
    }
}
