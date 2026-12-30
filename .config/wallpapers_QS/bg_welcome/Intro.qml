import QtQuick
import QtMultimedia

// ═══════════════════════════════════════════════════════════════════
//  Фільм входу: продовжує заставку завантаження (чорна діра → гіперстрибок → схід сонця) і вітає на ім'я.
//  Звук — в усіх темах уривок «Pulsewidth» (Aphex Twin; tools/themes/sfx_mountains.py), а якщо його нема — музика теми. skip() — м'яко перервати (клавіша або клік).
//  Якщо відео не пішло за 3 с (немає кодека, збій) — лише вітання, екран не застрягне.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: fi
    property string qsDir: ""
    property string theme: "sky"
    property string name: Tr.t("друже")
    property string font: "Geologica"
    property string font2: "Geologica"
    property color accent: "#ffd9ec"
    property real volume: 0.7                // 0 — без звуку
    property bool over: false                // фільм закінчився (або його пропустили) — можна показувати решту
    property bool quiet: false               // звук теж стих
    signal finished()
    function skip() { if (fi.over) return; fi.end(); mute.restart() }
    function end() { if (fi.over) return; hello.shown = false; fi.over = true; if (mus.playbackState !== MediaPlayer.PlayingState) fi.quiet = true; fi.finished() }
    function hush() { mute.duration = 380; mute.restart() }

    Rectangle { anchors.fill: parent; color: "black" }
    MediaPlayer {
        id: vid
        source: fi.ready ? "file://" + fi.qsDir + "/bg_welcome/intro.mp4" : ""
        videoOutput: vo; autoPlay: true
        onErrorOccurred: (e, s) => { console.warn("фільм входу: " + s); fi.plain() }
        onPlaybackStateChanged: if (playbackState === MediaPlayer.PlayingState) mus.play()
    }
    VideoOutput { id: vo; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop; endOfStreamPolicy: VideoOutput.KeepLastFrame }
    MediaPlayer {
        id: mus
        readonly property var dirs: ["custom/" + fi.theme, "original/mountains", "original/" + fi.theme, fi.theme]      // своє → Pulsewidth → музика теми
        property int at: 0
        source: fi.ready && fi.volume > 0 && at < dirs.length ? "file://" + fi.qsDir + "/sounds/" + dirs[at] + "/intro.ogg" : ""
        onErrorOccurred: if (at < dirs.length) Qt.callLater(next)
        function next() { if (++at >= dirs.length) fi.quiet = true; else if (vid.playbackState === MediaPlayer.PlayingState && !fi.over) play() }
        audioOutput: AudioOutput { id: ao; volume: fi.volume }
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.EndOfMedia) fi.quiet = true
    }
    NumberAnimation { id: mute; target: ao; property: "volume"; to: 0; duration: 900; onFinished: { mus.stop(); fi.quiet = true } }
    property bool ready: false                // вмикається, коли всі властивості задано

    function plain() { if (!fi.over && !hello.shown) { hello.shown = true; endT.interval = 2600; endT.restart() } }
    FrameAnimation {
        running: !fi.over
        onTriggered: {
            if (vid.position >= 5850 && !hello.shown) hello.shown = true
            if (vid.position >= 9450 && !endT.running) { endT.interval = 250; endT.restart() }
        }
    }
    Timer { running: true; interval: 3000; onTriggered: if (vid.position < 200) fi.plain() }
    Timer { id: endT; onTriggered: fi.end() }

    Greeting {
        id: hello
        x: (parent.width - width) / 2; y: parent.height * 0.20
        name: fi.name; font: fi.font; font2: fi.font2; accent: fi.accent; size: Math.min(74, parent.width * 0.036)
    }
    Text {                                   // підказка — лише на початку й тихо
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 30
        text: Tr.t("будь-яка клавіша — пропустити"); color: "#ffffff"; font.family: fi.font2; font.pixelSize: 13
        opacity: 0
        SequentialAnimation on opacity {
            PauseAnimation { duration: 700 } NumberAnimation { to: 0.45; duration: 600 } PauseAnimation { duration: 2000 } NumberAnimation { to: 0; duration: 500 }
        }
    }
    MouseArea { anchors.fill: parent; enabled: !fi.over; onPressed: fi.skip() }
}
