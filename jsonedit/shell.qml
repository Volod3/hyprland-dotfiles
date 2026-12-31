//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls.Fusion
import QtQuick.Layouts
import QtQuick.Dialogs
import "scan.js" as Scan

// ZaZe0_NotO, tired of commas
ShellRoot {
    FloatingWindow {
        id: win
        title: "JSON editor"
        implicitWidth: 1060
        implicitHeight: 740
        color: cfg.background

        readonly property string home: Quickshell.env("HOME")
        property var cfg: ({ background: "#111a30", surface: "#1c2945", text: "#dce4f7", accent: "#f2b48c",
                             fontSize: 14, radius: 10, backup: true, scanQml: true, autosave: false, recent: [] })
        property bool started: false
        property string file: ""
        property var qml: []
        property var all: []
        property var edits: ({})
        property string section: ""
        property string status: ""
        property bool discard: false
        readonly property int pending: Object.keys(edits).length
        readonly property var sections: {
            const s = [];
            all.forEach(r => { const n = sec(r); if (s.indexOf(n) < 0) s.push(n); });
            return s;
        }
        readonly property var shown: {
            const q = search.text.toLowerCase();
            return all.filter(r => q ? (r.id + " " + r.note).toLowerCase().indexOf(q) >= 0 : sec(r) === section);
        }
        onShownChanged: refresh()

        function sec(r) { return r.path.length > 1 ? String(r.path[0]) : "general"; }
        function refresh() {
            const y = list.contentY;
            list.model = shown;
            list.forceLayout();
            list.contentY = Math.max(0, Math.min(y, list.contentHeight - list.height));
        }
        function open(p) {
            p = p.trim().replace(/^~/, home);
            if (!p) return;
            const recent = [p].concat((cfg.recent || []).filter(x => x !== p)).slice(0, 6);
            try { conf.setText(Scan.set(conf.text(), ["recent"], recent)); conf.reload(); }
            catch (e) { console.warn("config.json:", e.message); }
            qml = []; all = []; edits = {}; section = ""; status = ""; search.clear();
            if (file === p) json.reload();
            else file = p;
        }
        function close() {
            if (pending && !discard) { discard = true; return; }
            discard = false; edits = {}; file = ""; all = []; status = "";
        }
        function rebuild() {
            try {
                all = Scan.rows(json.text(), qml);
                if (sections.indexOf(section) < 0) section = sections[0] || "";
            } catch (e) { all = []; status = "Error in the file: " + e.message; }
        }
        function change(row, v) {
            const e = Object.assign({}, edits);
            if (JSON.stringify(v) === JSON.stringify(row.value)) delete e[row.id];
            else e[row.id] = { path: row.path, v: v };
            edits = e;
            discard = false;
            if (live.checked) autosave.restart();
        }
        function save() {
            if (!pending) return;
            try {
                const old = json.text();
                let t = old;
                for (const id in edits) t = Scan.set(t, edits[id].path, edits[id].v);
                Scan.parse(t);
                if (cfg.backup) backup.setText(old);
                json.setText(t);
                edits = {};
                status = "Saved";
                rebuild();
            } catch (e) { status = "Not saved: " + e.message; }
        }

        FileView {
            id: conf
            path: Quickshell.shellPath("config.json")
            blockLoading: true
            blockWrites: true
            watchChanges: true
            onFileChanged: reload()
            onLoaded: {
                try { win.cfg = Object.assign({}, win.cfg, Scan.parse(text()).value); }
                catch (e) { win.status = "config.json: " + e.message; }
                if (!win.started) {
                    win.started = true;
                    const p = Quickshell.env("JSONEDIT_FILE") || win.cfg.startFile;
                    if (p) Qt.callLater(win.open, p);
                }
            }
        }
        FileView {
            id: json
            path: win.file
            blockLoading: true
            watchChanges: true
            onFileChanged: reload()
            onLoaded: { win.rebuild(); if (win.cfg.scanQml && !scan.running) scan.running = true; }
            onLoadFailed: if (win.file) win.status = "Can't read " + win.file
            onSaveFailed: win.status = "Can't write " + win.file
        }
        FileView { id: backup; path: win.file ? win.file + ".bak" : ""; preload: false }
        Process {
            id: scan
            command: ["sh", "-c", "for f in \"$1\"/*.qml; do [ -f \"$f\" ] || continue; printf '\\001%s\\n' \"${f##*/}\"; cat \"$f\"; done", "sh", win.file.replace(/\/[^\/]*$/, "") || "."]
            stdout: StdioCollector {
                onStreamFinished: {
                    let found = [], top = {};
                    try { top = Scan.parse(json.text()).value; } catch (e) {}
                    text.split("\u0001").slice(1).forEach(src => {
                        const arrow = /(\w+\.json)\s*->\s*(\w+)/.exec(src);
                        const name = arrow ? arrow[2] : src.split("\n")[0].replace(".qml", "").toLowerCase();
                        const mine = arrow && win.file.endsWith("/" + arrow[1]);
                        if (mine || top[name] !== undefined) found = found.concat(Scan.scanQml(src, name));
                    });
                    win.qml = found;
                    win.rebuild();
                }
            }
        }
        Timer { id: autosave; interval: 400; onTriggered: win.save() }
        Shortcut { sequence: "Ctrl+S"; onActivated: win.save() }
        Shortcut { sequence: "Ctrl+O"; onActivated: chooser.open() }
        Shortcut { sequence: "Ctrl+F"; onActivated: search.forceActiveFocus() }

        Control {
            anchors.fill: parent
            anchors.margins: 16
            palette {
                window: win.cfg.background; windowText: win.cfg.text; base: win.cfg.surface; text: win.cfg.text
                button: win.cfg.surface; buttonText: win.cfg.text; highlight: win.cfg.accent
                highlightedText: win.cfg.background; placeholderText: "#8090b0"
            }
            font.pixelSize: win.cfg.fontSize

            ColumnLayout {
                visible: !win.file
                anchors.centerIn: parent
                width: Math.min(parent.width, 560)
                spacing: 10
                Label { text: "Which JSON are we editing?"; font.pixelSize: win.cfg.fontSize * 2; font.bold: true }
                Button { Layout.fillWidth: true; implicitHeight: 48; highlighted: true; text: "Choose a file…"; onClicked: chooser.open() }
                TextField { Layout.fillWidth: true; placeholderText: "or paste a path and press Enter"; onAccepted: win.open(text) }
                Repeater {
                    model: win.cfg.recent || []
                    delegate: ItemDelegate {
                        required property string modelData
                        Layout.fillWidth: true
                        text: modelData.replace(win.home, "~")
                        onClicked: win.open(modelData)
                    }
                }
                Button { text: "Editor settings"; flat: true; onClicked: win.open(conf.path) }
                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: win.status }
            }

            ColumnLayout {
                visible: !!win.file
                anchors.fill: parent
                spacing: 12
                RowLayout {
                    spacing: 10
                    Button { text: win.discard ? "Drop the changes?" : "← Files"; onClicked: win.close() }
                    Label { Layout.fillWidth: true; elide: Text.ElideMiddle; font.bold: true; text: win.file.replace(win.home, "~") }
                    TextField { id: search; Layout.preferredWidth: 240; placeholderText: "Search (Ctrl+F)" }
                }
                RowLayout {
                    spacing: 12
                    ListView {
                        Layout.preferredWidth: 180
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: win.sections
                        delegate: ItemDelegate {
                            required property string modelData
                            width: 180
                            text: modelData + "  (" + win.all.filter(r => win.sec(r) === modelData).length + ")"
                            highlighted: modelData === win.section && !search.text
                            onClicked: { search.clear(); win.section = modelData; list.positionViewAtBeginning(); }
                        }
                    }
                    ListView {
                        id: list
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        ScrollBar.vertical: ScrollBar {}
                        delegate: Rectangle {
                            id: card
                            required property var modelData
                            readonly property bool dirty: !!win.edits[modelData.id]
                            readonly property var v: dirty ? win.edits[modelData.id].v : modelData.value
                            readonly property string kind: typeof modelData.value
                            readonly property var options: Scan.choices(modelData.note, modelData.value)
                            readonly property bool isColor: kind === "string" && /^#[0-9a-f]{6}$/i.test(v)
                            readonly property bool isUnit: kind === "number" && /alpha|opacity/i.test(modelData.id) && v >= 0 && v <= 1
                            width: list.width - 14
                            height: line.implicitHeight + 20
                            radius: win.cfg.radius
                            color: win.cfg.surface
                            border.width: dirty ? 1 : 0
                            border.color: win.cfg.accent

                            RowLayout {
                                id: line
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 10
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Label {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: search.text ? card.modelData.id : card.modelData.path.slice(card.modelData.path.length > 1 ? 1 : 0).join(" › ")
                                    }
                                    Label {
                                        visible: text !== ""
                                        Layout.fillWidth: true
                                        wrapMode: Text.Wrap
                                        opacity: 0.6
                                        font.pixelSize: win.cfg.fontSize - 2
                                        text: (card.modelData.inFile ? "" : "Default, not in the file. ") + card.modelData.note
                                    }
                                }
                                Switch { visible: card.kind === "boolean"; checked: card.v === true; onToggled: win.change(card.modelData, checked) }
                                ComboBox {
                                    visible: card.options.length > 0
                                    model: card.options
                                    currentIndex: card.options.indexOf(card.v)
                                    onActivated: win.change(card.modelData, currentText)
                                }
                                Slider {
                                    visible: card.isUnit
                                    Layout.preferredWidth: 130
                                    value: card.isUnit ? card.v : 0
                                    stepSize: 0.01
                                    onPressedChanged: if (!pressed) { win.change(card.modelData, Math.round(value * 100) / 100); field.text = String(card.v); }
                                }
                                Rectangle {
                                    visible: card.isColor
                                    implicitWidth: 30; implicitHeight: 30; radius: 8
                                    color: card.isColor ? card.v : "transparent"
                                    border.color: win.cfg.text
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: { picker.row = card.modelData; picker.selectedColor = card.v; picker.open(); }
                                    }
                                }
                                TextField {
                                    id: field
                                    visible: card.kind !== "boolean" && !card.options.length
                                    Layout.preferredWidth: card.kind === "number" ? 90 : 240
                                    text: card.kind === "object" ? JSON.stringify(card.v) : String(card.v)
                                    onEditingFinished: {
                                        let x = text;
                                        try {
                                            if (card.kind === "object") x = JSON.parse(text);
                                            else if (card.kind === "number") {
                                                x = Number(text.replace(",", "."));
                                                if (!text.trim() || isNaN(x)) throw new Error("needs a number");
                                            }
                                        } catch (e) { win.status = card.modelData.id + ": " + e.message; return; }
                                        if (JSON.stringify(x) !== JSON.stringify(card.v)) win.change(card.modelData, x);
                                    }
                                }
                                ToolButton {
                                    text: "↺"
                                    opacity: card.dirty ? 1 : 0.2
                                    enabled: card.dirty
                                    onClicked: { win.change(card.modelData, card.modelData.value); win.refresh(); }
                                }
                            }
                        }
                    }
                }
                RowLayout {
                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: win.status }
                    CheckBox { id: live; text: "Save right away"; checked: win.cfg.autosave }
                    Button { text: win.pending ? "Save (" + win.pending + ")" : "Save"; highlighted: true; enabled: win.pending > 0; onClicked: win.save() }
                }
            }
        }
        FileDialog {
            id: chooser
            title: "Choose a JSON file"
            currentFolder: "file://" + win.home + "/.config"
            nameFilters: ["JSON (*.json *.jsonc)", "All files (*)"]
            onAccepted: win.open(decodeURIComponent(String(selectedFile)).replace(/^file:\/\//, ""))
        }
        ColorDialog {
            id: picker
            property var row
            onAccepted: { win.change(row, String(selectedColor)); win.refresh(); }
        }
    }
}
