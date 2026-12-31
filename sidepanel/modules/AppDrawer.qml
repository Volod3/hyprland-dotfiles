import Quickshell
import Quickshell.Wayland
import QtQuick

PanelWindow {
    id: drawer

    required property var panel

    readonly property var theme: panel.theme
    readonly property bool enabledOpt: panel.gopt("apps", "enabled", true) !== false
    readonly property bool open: panel.open && enabledOpt
    readonly property int drawerW: panel.gopt("apps", "width", 400)
    readonly property int drawerH: panel.gopt("apps", "height", 720)
    readonly property int gapW: panel.gopt("apps", "gap", 10)
    readonly property int columns: Math.max(1, parseInt(panel.gopt("apps", "columns", 5), 10) || 5)

    readonly property bool collapsed: panel.gopt("apps", "collapsed", false) === true
    readonly property int tabW: panel.gopt("apps", "toggle", ({})).width || 14
    readonly property int tabH: panel.gopt("apps", "toggle", ({})).height || 64
    property real expand: collapsed ? 0 : 1
    Behavior on expand { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    onCollapsedChanged: if (!collapsed && open) searchInput.forceActiveFocus()

    property string query: ""
    property string category: "all"

    function toList(v) { return (v !== null && v !== undefined && typeof v.length === "number") ? Array.prototype.slice.call(v) : [] }

    readonly property var pinnedIds: toList(panel.gopt("apps", "pinned", [])).map(String)

    readonly property var allApps: {
        const src = DesktopEntries.applications.values
        const out = []
        for (let i = 0; i < src.length; i++) {
            const e = src[i]
            if (e && !e.noDisplay && e.name) out.push(e)
        }
        out.sort((a, b) => a.name.localeCompare(b.name))
        return out
    }

    readonly property var pinnedApps: {
        const n = allApps.length
        const out = []
        for (let i = 0; i < pinnedIds.length; i++) {
            const e = DesktopEntries.byId(pinnedIds[i]) || DesktopEntries.heuristicLookup(pinnedIds[i])
            if (e) out.push(e)
            else if (n > 0) console.warn("[sidepanel] pinned app not found: " + pinnedIds[i])
        }
        return out
    }

    readonly property var cats: [
        { key: "all",      label: "All",         match: [] },
        { key: "games",    label: "Games",        match: ["Game"] },
        { key: "net",      label: "Internet",    match: ["Network", "WebBrowser", "Chat", "InstantMessaging", "Email"] },
        { key: "media",    label: "Media", match: ["AudioVideo", "Audio", "Video"] },
        { key: "graphics", label: "Graphics",     match: ["Graphics"] },
        { key: "dev",      label: "Dev",    match: ["Development"] },
        { key: "office",   label: "Office",        match: ["Office"] },
        { key: "system",   label: "System",     match: ["System", "Settings"] },
        { key: "utils",    label: "Utilities",     match: ["Utility"] }
    ]

    function hasCat(e, match) {
        const c = toList(e.categories)
        for (let i = 0; i < match.length; i++) if (c.indexOf(match[i]) !== -1) return true
        return false
    }

    readonly property var visibleCats: cats.filter(c => c.match.length === 0 || allApps.some(e => hasCat(e, c.match)))

    function matches(e, q) {
        const hay = [e.name, e.genericName, e.comment, e.id].concat(toList(e.keywords)).join(" ").toLowerCase()
        return q.split(/\s+/).every(w => hay.indexOf(w) !== -1)
    }

    readonly property var filtered: {
        const q = query.trim().toLowerCase()
        const c = cats.find(x => x.key === category) || cats[0]
        return allApps.filter(e => (c.match.length === 0 || hasCat(e, c.match)) && (q === "" || matches(e, q)))
    }

    function iconOf(e) {
        const ic = e && e.icon ? String(e.icon) : ""
        if (ic.startsWith("/")) return "file://" + ic
        return Quickshell.iconPath(ic, "application-x-executable")
    }
    function isPinned(e) { return pinnedIds.indexOf(e.id) !== -1 }
    function togglePin(e) {
        const p = pinnedIds.slice()
        const i = p.indexOf(e.id)
        if (i === -1) p.push(e.id)
        else p.splice(i, 1)
        panel.setPinned(p)
    }
    function launch(e) {
        if (!e) return
        e.execute()
        panel.open = false
    }

    onOpenChanged: {
        if (open) {
            if (!collapsed) searchInput.forceActiveFocus()
        } else {
            searchInput.text = ""
            category = "all"
        }
    }

    screen: panel.pickScreen()
    visible: enabledOpt && panel.shown
    color: "transparent"

    anchors {
        top: true
        left: !panel.isRight
        right: panel.isRight
    }
    margins {
        top: panel.gopt("panel", "marginTop", 56, "top")
        left: 0
        right: 0
    }
    readonly property int bodyX: panel.isRight ? 0 : panel.panelW + 10 + gapW
    implicitWidth: panel.panelW + 10 + gapW + drawerW
    implicitHeight: drawerH
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sidepanel-apps"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        x: drawer.bodyX + content.x
        y: 0
        width: drawer.collapsed ? 0 : drawer.drawerW
        height: drawer.height

        Region {
            x: tab.x + content.x
            y: tab.y
            width: tab.width
            height: tab.height
        }
    }

    Item {
        id: content
        width: drawer.width
        height: drawer.height
        x: panel.slideX
        opacity: panel.slideOpacity
        focus: true

        Keys.onEscapePressed: panel.open = false

        Rectangle {
            id: body
            x: drawer.bodyX
            width: drawer.drawerW
            height: parent.height
            radius: panel.appsBorder.radius
            color: drawer.theme.bg

            visible: drawer.expand > 0.01
            opacity: drawer.expand
            transform: Scale {
                origin.x: tab.x + tab.width / 2 - body.x
                origin.y: tab.y + tab.height / 2
                xScale: drawer.expand
                yScale: 0.15 + 0.85 * drawer.expand
            }

            BorderFx {
                anchors.fill: parent
                z: 100
                spec: panel.appsBorder
            }

            Column {
                id: headerCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                spacing: 10

                Text {
                    visible: drawer.pinnedApps.length > 0
                    text: "Pinned"
                    color: drawer.theme.subtext
                    font.family: drawer.theme.textFont
                    font.pixelSize: 12
                    leftPadding: 6
                }

                Grid {
                    id: pinGrid
                    visible: drawer.pinnedApps.length > 0
                    width: parent.width
                    columns: drawer.columns
                    spacing: 6
                    readonly property real cellW: (width - (columns - 1) * spacing) / columns

                    Repeater {
                        model: drawer.pinnedApps

                        Rectangle {
                            id: pinCell
                            required property var modelData
                            width: pinGrid.cellW
                            height: 78
                            radius: 18
                            color: pma.containsMouse ? drawer.theme.tileHover : drawer.theme.tile
                            scale: pma.pressed ? 0.94 : 1.0
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                            Image {
                                id: pinIcon
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 10
                                width: 38
                                height: 38
                                sourceSize: Qt.size(76, 76)
                                source: drawer.iconOf(pinCell.modelData)
                                smooth: true
                                asynchronous: true
                            }
                            Text {
                                anchors { top: pinIcon.bottom; topMargin: 5; left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4 }
                                text: pinCell.modelData.name
                                color: drawer.theme.text
                                font.family: drawer.theme.textFont
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                            }
                            MouseArea {
                                id: pma
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (m) => m.button === Qt.RightButton
                                    ? drawer.togglePin(pinCell.modelData)
                                    : drawer.launch(pinCell.modelData)
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 42
                    radius: 21
                    color: drawer.theme.tile
                    border.width: 1
                    border.color: searchInput.activeFocus ? drawer.theme.accent : drawer.theme.border

                    Text {
                        id: searchIcon
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        text: "\uf002"
                        font.family: drawer.theme.iconFont
                        font.pixelSize: 14
                        color: drawer.theme.subtext
                    }

                    TextInput {
                        id: searchInput
                        anchors { left: searchIcon.right; leftMargin: 10; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        color: drawer.theme.text
                        selectionColor: drawer.theme.accent
                        selectedTextColor: drawer.theme.onAccent
                        font.family: drawer.theme.textFont
                        font.pixelSize: 14
                        clip: true
                        selectByMouse: true

                        onTextChanged: { drawer.query = text; list.currentIndex = 0 }
                        Keys.onEscapePressed: panel.open = false
                        Keys.onReturnPressed: drawer.launch(drawer.filtered[list.currentIndex])
                        Keys.onEnterPressed: drawer.launch(drawer.filtered[list.currentIndex])
                        Keys.onDownPressed: list.incrementCurrentIndex()
                        Keys.onUpPressed: list.decrementCurrentIndex()

                        Text {
                            visible: !searchInput.text.length
                            text: "Search apps…"
                            color: drawer.theme.subtext
                            font: searchInput.font
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: drawer.visibleCats

                        Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool sel: drawer.category === modelData.key
                            width: chipText.implicitWidth + 22
                            height: 28
                            radius: 14
                            color: sel ? drawer.theme.accent : (cma.containsMouse ? drawer.theme.tileHover : drawer.theme.tile)
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                id: chipText
                                anchors.centerIn: parent
                                text: chip.modelData.label
                                color: chip.sel ? drawer.theme.onAccent : drawer.theme.text
                                font.family: drawer.theme.textFont
                                font.pixelSize: 12
                            }
                            MouseArea {
                                id: cma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { drawer.category = chip.modelData.key; list.currentIndex = 0 }
                            }
                        }
                    }
                }
            }

            ListView {
                id: list
                anchors { left: parent.left; right: parent.right; top: headerCol.bottom; bottom: parent.bottom; leftMargin: 10; rightMargin: 10; topMargin: 10; bottomMargin: 14 }
                clip: true
                spacing: 2
                model: drawer.filtered
                currentIndex: 0
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width
                    height: 44
                    radius: 14
                    color: (lma.containsMouse || (ListView.isCurrentItem && drawer.query.length > 0)) ? drawer.theme.tileHover : "transparent"

                    Image {
                        id: rowIcon
                        anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                        width: 28
                        height: 28
                        sourceSize: Qt.size(56, 56)
                        source: drawer.iconOf(row.modelData)
                        smooth: true
                        asynchronous: true
                    }
                    Text {
                        anchors { left: rowIcon.right; leftMargin: 12; right: pinMark.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: row.modelData.name
                        color: drawer.theme.text
                        font.family: drawer.theme.textFont
                        font.pixelSize: 14
                        elide: Text.ElideRight
                    }
                    Text {
                        id: pinMark
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        text: String.fromCodePoint(0xf0403)
                        visible: drawer.isPinned(row.modelData)
                        color: drawer.theme.accent
                        font.family: drawer.theme.iconFont
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: lma
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: (m) => m.button === Qt.RightButton
                            ? drawer.togglePin(row.modelData)
                            : drawer.launch(row.modelData)
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: "Nothing found"
                    color: drawer.theme.subtext
                    font.family: drawer.theme.textFont
                    font.pixelSize: 13
                }
            }
        }

        Rectangle {
            id: tab
            readonly property real cx: panel.isRight ? drawer.drawerW + drawer.gapW / 2 : panel.panelW + 10 + drawer.gapW / 2
            readonly property bool pointsIn: drawer.collapsed === panel.isRight
            z: 200
            width: drawer.tabW
            height: drawer.tabH
            x: cx - width / 2
            y: drawer.drawerH / 2 - height / 2
            radius: width / 2
            color: tma.containsMouse ? drawer.theme.accent : drawer.theme.bg
            border.width: 1
            border.color: panel.tint(panel.appsBorder.color, Math.max(0.35, Number(panel.appsBorder.opacity)))
            scale: tma.pressed ? 0.9 : 1.0
            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

            Text {
                anchors.centerIn: parent
                text: tab.pointsIn ? "\uf053" : "\uf054"
                font.family: drawer.theme.iconFont
                font.pixelSize: 9
                color: tma.containsMouse ? drawer.theme.onAccent : drawer.theme.text
            }
            MouseArea {
                id: tma
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.setCollapsed(!drawer.collapsed)
            }
        }
    }
}
