import QtQuick
import QtMultimedia

Item {
    id: root

    property var cfg: ({})
    property string src: ""

    function opt(k, d) { return (cfg && cfg[k] !== undefined) ? cfg[k] : d; }

    function ctl(k, d) {
        const c = cfg ? cfg.controls : undefined;
        if (c === true) return d;
        if (c && typeof c === "object") return c[k] !== undefined ? c[k] : d;
        return false;
    }
    function style(k, d) {
        const c = cfg ? cfg.controls : undefined;
        return (c && typeof c === "object" && c[k] !== undefined) ? c[k] : d;
    }
    function tint(c, a) {
        const col = Qt.color(c);
        return Qt.rgba(col.r, col.g, col.b, a);
    }
    function fmtBtn() { return player.playbackState === MediaPlayer.PlayingState ? "⏸" : "▶"; }
    function toggle() {
        if (player.playbackState === MediaPlayer.PlayingState) player.pause();
        else player.play();
    }

    readonly property real natW: out.sourceRect.width
    readonly property real natH: out.sourceRect.height

    property bool curMuted: opt("muted", true)
    property real curVolume: opt("volume", 0.5)
    property bool started: false

    readonly property bool showPause: ctl("pause", true)
    readonly property bool showSeek: ctl("seek", true)
    readonly property bool showVolume: ctl("volume", true)
    readonly property bool anyControls: showPause || showSeek || showVolume
    readonly property color cAccent: style("color", "#ffffff")

    component SliderBar: Item {
        id: sb
        property real value: 0
        property color accent: "#ffffff"
        property real trackHeight: 4
        property bool dragging: false
        property real dragValue: 0
        signal moved(real v)
        signal committed(real v)
        readonly property real shown: (dragging || holdTimer.running) ? dragValue : value

        implicitHeight: 16

        Timer { id: holdTimer; interval: 300 }

        Rectangle {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: sb.trackHeight
            radius: height / 2
            color: Qt.rgba(sb.accent.r, sb.accent.g, sb.accent.b, 0.25)

            Rectangle {
                id: fillBar
                height: parent.height
                radius: height / 2
                color: sb.accent
                width: parent.width * Math.max(0, Math.min(1, sb.shown))
            }
            Rectangle {
                width: 12; height: 12; radius: 6
                color: sb.accent
                anchors.verticalCenter: parent.verticalCenter
                x: fillBar.width - width / 2
                scale: sb.dragging ? 1.3 : (area.containsMouse ? 1 : 0.7)
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            anchors.topMargin: -6
            anchors.bottomMargin: -6
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor

            function frac(mx) { return Math.max(0, Math.min(1, mx / width)); }

            onPressed: mouse => { sb.dragging = true; sb.dragValue = frac(mouse.x); sb.moved(sb.dragValue); }
            onPositionChanged: mouse => { if (pressed && sb.dragging) { sb.dragValue = frac(mouse.x); sb.moved(sb.dragValue); } }
            onReleased: { sb.dragging = false; holdTimer.restart(); sb.committed(sb.dragValue); }
            onCanceled: sb.dragging = false
        }
    }

    MediaPlayer {
        id: player
        source: root.src
        videoOutput: out
        audioOutput: AudioOutput { volume: root.curVolume; muted: root.curMuted }
        loops: root.opt("loop", true) ? MediaPlayer.Infinite : 1
        playbackRate: root.opt("speed", 1.0)

        onSourceChanged: root.started = false

        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia && !root.started) {
                root.started = true;
                if (root.opt("autoplay", true)) play();
                else pause();
            }
        }
        onErrorOccurred: (error, errorString) => console.warn("widgets: video", root.src, "—", errorString)
    }

    VideoOutput {
        id: out
        anchors.fill: parent
        fillMode: {
            const f = root.opt("fit", "contain");
            return f === "cover" ? VideoOutput.PreserveAspectCrop
                 : (f === "stretch" ? VideoOutput.Stretch : VideoOutput.PreserveAspectFit);
        }
    }

    HoverHandler { id: hover }

    MouseArea {
        anchors.fill: parent
        enabled: root.opt("clickToPause", false)
        onClicked: root.toggle()
    }

    Item {
        id: bar
        visible: root.anyControls && opacity > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.style("margin", 10)
        height: root.style("height", 32)
        opacity: (root.ctl("always", false) || hover.hovered || seekBar.dragging || volBar.dragging) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: root.tint(root.style("backgroundColor", "#000000"), root.style("backgroundAlpha", 0.45))
        }

        Item {
            id: pauseBtn
            visible: root.showPause
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: root.showPause ? parent.height : 0
            height: parent.height

            Text {
                anchors.centerIn: parent
                text: root.fmtBtn()
                color: root.cAccent
                font.pixelSize: parent.height * 0.5
                scale: pauseMouse.pressed ? 0.85 : (pauseMouse.containsMouse ? 1.15 : 1)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
            }
            MouseArea {
                id: pauseMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggle()
            }
        }

        SliderBar {
            id: seekBar
            visible: root.showSeek
            anchors.left: root.showPause ? pauseBtn.right : parent.left
            anchors.right: root.showVolume ? volBox.left : parent.right
            anchors.leftMargin: 8
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            accent: root.cAccent
            value: player.duration > 0 ? player.position / player.duration : 0
            onCommitted: v => { if (player.seekable && player.duration > 0) player.position = v * player.duration; }
        }

        Item {
            id: volBox
            visible: root.showVolume
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: root.showVolume ? 24 + 8 + root.style("volumeWidth", 70) : 0
            height: parent.height

            Text {
                id: volIcon
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: (root.curMuted || root.curVolume <= 0) ? "🔇" : (root.curVolume < 0.5 ? "🔉" : "🔊")
                color: root.cAccent
                font.pixelSize: parent.height * 0.45
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.curMuted && root.curVolume <= 0) root.curVolume = 0.5;
                        root.curMuted = !root.curMuted;
                    }
                }
            }
            SliderBar {
                id: volBar
                anchors.left: volIcon.right
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                accent: root.cAccent
                value: root.curMuted ? 0 : root.curVolume
                onMoved: v => { root.curVolume = v; root.curMuted = v <= 0; }
            }
        }
    }
}
