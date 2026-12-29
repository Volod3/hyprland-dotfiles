pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import QtQuick

// Стан системи з подій (D-Bus, PipeWire, Hyprland) — без опитувань і зайвих процесів.
// CPU / пам'ять / температура читаються з /proc лише коли їх видно (watchers > 0).
Singleton {
    id: st
    // ── звук ──
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var mic: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [st.sink, st.mic].filter(x => x) }
    readonly property real vol: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property real micVol: mic && mic.audio ? mic.audio.volume : 0
    readonly property bool micMuted: mic && mic.audio ? mic.audio.muted : false
    readonly property bool headset: !!sink && /bluez|headphone|headset/i.test(sink.name || "")
    readonly property string volIcon: muted || vol <= 0 ? "󰝟" : headset ? "󰋋" : vol < 0.34 ? "󰕿" : vol < 0.67 ? "󰖀" : "󰕾"
    function setVol(v, top) { if (sink && sink.audio) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(top || 1, v)); volNote(v) } }
    property int _vn: -1
    function volNote(v) {                      // коліщатко й повзунок грають ноту на кожній сходинці 5 % (tools/sfx)
        const k = Math.round(Math.max(0, Math.min(1, v)) * 20)
        if (k === _vn) return
        _vn = k; vnT.restart(); Quickshell.execDetached([Quickshell.env("HOME") + "/.config/wallpapers_QS/tools/sfx", "volume", String(k * 5)])
    }
    Timer { id: vnT; interval: 700; onTriggered: st._vn = -1 }
    function setMic(v) { if (mic && mic.audio) mic.audio.volume = Math.max(0, Math.min(1, v)) }
    function mute() { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }
    function muteMic() { if (mic && mic.audio) mic.audio.muted = !mic.audio.muted }

    // ── батарея ──
    readonly property var bat: UPower.displayDevice
    readonly property bool hasBat: !!bat && bat.isLaptopBattery
    readonly property int pct: hasBat ? Math.round(bat.percentage * 100) : 0
    readonly property bool ac: !UPower.onBattery
    readonly property bool charging: hasBat && bat.state === UPowerDeviceState.Charging
    readonly property string batIcon: charging ? "󰂄" : ac ? "󰚥" : ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"][Math.max(0, Math.min(10, Math.round(pct / 10)))]
    readonly property string profile: PowerProfiles.profile === PowerProfile.Performance ? "performance" : PowerProfiles.profile === PowerProfile.PowerSaver ? "power-saver" : "balanced"
    onProfileChanged: Sh.profile = profile
    Component.onCompleted: { Sh.profile = profile; layP.running = true }

    // ── мережа й Bluetooth ──
    readonly property var netDev: Networking.devices.values.find(d => d.connected) || null
    readonly property bool online: netDev !== null
    readonly property bool wifi: !!netDev && netDev.type === DeviceType.Wifi
    readonly property string netName: { if (!netDev) return "Немає мережі"; if (!wifi) return "Дротова"
                                        const n = netDev.networks.values.find(x => x.connected); return n ? n.name : "Wi-Fi" }
    readonly property string netIcon: !online ? "󰲛" : wifi ? "󰤨" : "󰈀"
    readonly property var bt: Bluetooth.defaultAdapter
    readonly property bool btOn: !!bt && bt.enabled
    readonly property var btDev: Bluetooth.devices.values.find(d => d.connected) || null
    readonly property string btIcon: !btOn ? "󰂲" : btDev ? "󰂱" : "󰂯"

    // ── хвилька звуку на панелі: cava працює, лише поки щось грає ──
    property var wave: []
    readonly property var player: Mpris.players.values.find(p => p.isPlaying) || Mpris.players.values[0] || null
    readonly property alias sounding: snd.on
    Sounding { id: snd }
    // справжнє «на весь екран». w.hasFullscreen тут не годиться: Hyprland ставить його і єдиному вікну на столі (fullscreen_on_one_column),
    // тож оболонка щоразу викидала свої вікна й створювала їх наново — ривок 90 мс при перемиканні столів
    function isFull(w) { return !!w && w.toplevels.values.some(t => !!t.wayland && t.wayland.fullscreen) }
    readonly property bool fullscreen: { const a = Hyprland.workspaces.values.filter(w => w.active); return a.length > 0 && a.every(w => isFull(w)) === true }      // гра чи відео на весь екран — панелі не видно
    readonly property bool waveOn: (S.user["ui.wave"] !== false || S.user["fx.toy"] !== false) && profile !== "power-saver" && sounding && !fullscreen && Quickshell.env("NSHELL_NOBAR") !== "1"
    onWaveOnChanged: { cavaP.running = waveOn; if (!waveOn) wave = [] }
    Timer { id: cavaT; interval: 1500; onTriggered: if (st.waveOn) cavaP.running = true }        // cava впала (звук перезапустився) — підняти знову
    Process {
        id: cavaP
        onRunningChanged: if (!running && st.waveOn) cavaT.restart()
        command: ["sh", "-c", 'f="${XDG_RUNTIME_DIR:-/tmp}/nshell-cava.conf"; printf "[general]\\nbars = 14\\nframerate = 60\\n[input]\\nmethod = pulse\\nsource = auto\\n[smoothing]\\nnoise_reduction = 72\\n[output]\\nchannels = mono\\nmethod = raw\\nraw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\nbar_delimiter = 59\\nframe_delimiter = 10\\n" > "$f"; exec cava -p "$f"']
        stdout: SplitParser { onRead: d => { if (st.waveOn) st.wave = d.split(";").filter(x => x.length).map(Number) } }
    }

    // ── розкладка ──
    property string lang: "US"
    function langOf(n) { return ({ "Ukrainian": "UA", "English (US)": "US", "English (UK)": "EN", "Polish": "PL", "German": "DE" })[n] || String(n).slice(0, 2).toUpperCase() }
    Process { id: layP; command: ["hyprctl", "devices", "-j"]; stdout: StdioCollector { onStreamFinished: {
        try { const k = JSON.parse(text).keyboards; const m = k.find(x => x.main) || k[0]; if (m) st.lang = st.langOf(m.active_keymap) } catch (e) {} } } }
    Connections { target: Hyprland
        function onRawEvent(ev) { if (ev.name === "activelayout") st.lang = st.langOf(String(ev.data).split(",").slice(1).join(",")) } }

    // ── навантаження ──
    property int watchers: 0
    property int cpu: 0
    property int ram: 0
    property int temp: 0
    property var _last: null
    property real _at: 0
    property string tempPath: ""
    FileView { id: fStat; path: "/proc/stat"; blockLoading: true }
    FileView { id: fMem; path: "/proc/meminfo"; blockLoading: true }
    FileView { id: fTemp; path: st.tempPath; blockLoading: true; printErrors: false }
    Process { running: true
        command: ["sh", "-c", "for h in /sys/class/hwmon/*; do case $(cat $h/name) in coretemp|k10temp|zenpower|cpu_thermal) echo $h/temp1_input; exit;; esac; done; echo /sys/class/thermal/thermal_zone0/temp"]
        stdout: StdioCollector { onStreamFinished: st.tempPath = text.trim() } }
    Timer {
        property int n: 0
        interval: n < 2 ? 110 : 2000; repeat: true; triggeredOnStart: true; running: st.watchers > 0       // другий вимір — поки панелька ще не розсунулась: число не перескакує на очах
        onRunningChanged: n = 0
        onTriggered: { n++; st.sample() }
    }
    Timer { interval: 900; running: true; onTriggered: st.sample() }      // один вимір на старті — перше наведення одразу показує справжнє число, а не 0%
    function sample() {
            fStat.reload(); fMem.reload(); if (st.tempPath) fTemp.reload()
            const v = fStat.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number)
            const tot = v.reduce((a, b) => a + b, 0), idle = v[3] + v[4]
            if (st._last && tot > st._last[0] && Date.now() - st._at < 5000) st.cpu = Math.round(100 * (1 - (idle - st._last[1]) / (tot - st._last[0])))
            st._last = [tot, idle]; st._at = Date.now()       // давній вимір — це середнє за години, його не показуємо
            const m = k => { const r = new RegExp(k + ":\\s+(\\d+)").exec(fMem.text()); return r ? Number(r[1]) : 1 }
            st.ram = Math.round(100 * (1 - m("MemAvailable") / m("MemTotal")))
            if (st.tempPath) st.temp = Math.round(Number(fTemp.text()) / 1000)
    }

    // ── яскравість ──
    property string blPath: ""
    property int blMax: 1
    property real bright: 0
    Process { running: true; command: ["sh", "-c", "for d in /sys/class/backlight/*; do echo $d $(cat $d/max_brightness); break; done"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim().split(" "); if (p.length === 2) { st.blMax = Number(p[1]); st.blPath = p[0] } } } }
    FileView { id: fBl; path: st.blPath ? st.blPath + "/brightness" : ""; watchChanges: true; blockLoading: true; printErrors: false
               onFileChanged: reload(); onLoaded: st.bright = Math.pow(Number(text()) / st.blMax, 0.25) }
    function setBright(v) { bright = v; brT.v = v; if (!brT.running) brT.start() }
    Timer { id: brT; property real v; interval: 50; onTriggered: Quickshell.execDetached(["brightnessctl", "-q", "set", Math.max(1, Math.round(Math.pow(Math.max(0.05, v), 4) * st.blMax)) + ""]) }
    function refreshBright() { if (blPath) fBl.reload() }
}
