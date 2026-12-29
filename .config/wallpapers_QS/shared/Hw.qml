pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import QtQuick

// Що є в цього комп'ютера. Чого нема — того не показують ні панель, ні бокова панель, ні вікна.
// NSHELL_HW="battery,backlight" — прикинутись іншим комп'ютером (для перевірки): є лише перелічене.
Singleton {
    id: hw
    readonly property string fake: Quickshell.env("NSHELL_HW") || ""
    property var have: ["battery", "backlight", "kbd", "bt", "wifi", "net", "mic"]        // до першої відповіді — усе, щоб нічого не блимало
    function has(x) { return have.includes(x) }
    readonly property bool backlight: has("backlight")
    readonly property bool kbd: has("kbd")
    readonly property bool bt: fake ? has("bt") : has("bt") || Bluetooth.defaultAdapter !== null       // USB-адаптер встромили пізніше — з'явиться сам
    readonly property bool wifi: has("wifi")
    readonly property bool net: has("net")
    readonly property bool mic: fake ? has("mic") : Pipewire.defaultAudioSource !== null
    Process {
        running: hw.fake === ""
        command: ["sh", "-c", "e() { for f in $2; do [ -e \"$f\" ] && echo $1 && return; done; }; e battery '/sys/class/power_supply/BAT*'; e backlight '/sys/class/backlight/*'; e kbd '/sys/class/leds/*kbd_backlight*'; e bt '/sys/class/bluetooth/*'; e wifi '/sys/class/net/*/wireless'; command -v nmcli >/dev/null && echo net; echo mic"]
        stdout: StdioCollector { onStreamFinished: hw.have = text.trim().split("\n") }
    }
    Component.onCompleted: if (fake) have = fake.split(",")
}
