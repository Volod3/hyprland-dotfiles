import Quickshell
import QtQuick

// Меню значка трею у стилі оболонки (з підменю «всередину»)
Scope {
    id: tm
    property var win
    property var item: null
    property real x: 0
    property bool open: false
    property var stack: []
    function show() { if (!item) return; stack = [item.menu]; open = true }
    function hide() { open = false; stack = [] }
    LazyLoader {
        active: tm.open
        PopupWindow {
            id: pw
            visible: true
            color: "transparent"
            anchor.window: tm.win
            anchor.rect.x: Math.max(8, tm.x - 8); anchor.rect.y: S.top - 2
            implicitWidth: 280; implicitHeight: Math.max(20, col.implicitHeight + 16)
            grabFocus: true                      // клік поза меню закриває його сам Wayland
            onVisibleChanged: if (!visible) tm.hide()
            QsMenuOpener { id: op; menu: tm.stack.length ? tm.stack[tm.stack.length - 1] : null }
            Rectangle {
                anchors.fill: parent; radius: S.rCard; color: "transparent"
                id: tcard
                property real k: 0
                Component.onCompleted: k = 1
                opacity: Math.min(1, k * 1.6); scale: 0.92 + 0.08 * k; transformOrigin: Item.TopLeft
                Behavior on k { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }
                Glass { tint: S.panel; rim: 0.75; lens: 9; mouse: Qt.vector2d(th.point.position.x, th.point.position.y); lit: th.hovered ? 1 : 0; Behavior on lit { NumberAnimation { duration: 300 } } }
                HoverHandler { id: th }
                Column {
                    id: col; x: 8; y: 8; width: parent.width - 16
                    MenuRow { visible: tm.stack.length > 1; icon: "󰅁"; text: Tr.t("Назад"); onClicked: tm.stack = tm.stack.slice(0, -1) }
                    Repeater {
                        model: op.children
                        MenuRow {
                            required property var modelData
                            sep: modelData.isSeparator
                            text: String(modelData.text || "").replace(/_/g, "").replace(/&(?=\S)/g, "")
                            image: modelData.icon || ""
                            off: !modelData.enabled
                            on: modelData.checkState === Qt.Checked
                            hint: modelData.hasChildren ? "󰅂" : ""
                            onClicked: { if (modelData.hasChildren) tm.stack = tm.stack.concat([modelData]); else { modelData.triggered(); tm.hide() } }
                        }
                    }
                }
            }
        }
    }
}
