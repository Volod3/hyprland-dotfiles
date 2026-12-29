pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Яка це система: назва, логотип і колір — з /etc/os-release. Логотип на панелі й у «Про систему» сам стає логотипом твого дистрибутива.
// Невідомий дистрибутив бере логотип «батька» (ID_LIKE), а якщо й того немає — пінгвіна.   NSHELL_OS=fedora — прикинутись іншим (для перевірки).
Singleton {
    id: os
    FileView { id: f; path: "/etc/os-release"; blockLoading: true; printErrors: false }
    readonly property string fake: Quickshell.env("NSHELL_OS") || ""
    readonly property var kv: {
        const o = {}
        for (const l of (f.text() || "").split("\n")) { const m = l.match(/^([A-Z_]+)=["']?(.*?)["']?$/); if (m) o[m[1]] = m[2] }
        return o
    }
    readonly property string id: (fake || kv.ID || "linux").toLowerCase()
    readonly property string name: fake ? fake.charAt(0).toUpperCase() + fake.slice(1) : kv.NAME || "Linux"
    readonly property string version: fake ? "" : kv.VERSION_ID || (kv.BUILD_ID === "rolling" ? "rolling" : "")

    // значки Nerd Font (Font Logos)
    readonly property var book: ({
        arch: ["\uf303", "#1793d1"], archarm: ["\uf303", "#1793d1"], cachyos: ["\uf303", "#00aa87"], endeavouros: ["\uf322", "#7f3fbf"], manjaro: ["\uf312", "#35bf5c"], garuda: ["\uf337", "#8839ef"],
        artix: ["\uf31f", "#10a0cc"], arcolinux: ["\uf346", "#6790eb"], archcraft: ["\uf345", "#e05f65"], parabola: ["\uf340", "#797dac"], hyperbola: ["\uf33a", "#c0c0c0"], crystal: ["\uf348", "#a900ff"], xerolinux: ["\uf34a", "#888fe2"], biglinux: ["\uf347", "#189fc8"],
        debian: ["\uf306", "#d70a53"], ubuntu: ["\uf31b", "#e95420"], kubuntu: ["\uf333", "#0079c1"], linuxmint: ["\uf30e", "#87cf3e"], pop: ["\uf32a", "#48b9c7"], elementary: ["\uf309", "#64baff"], zorin: ["\uf32f", "#15a6f0"], neon: ["\uf331", "#20a6a4"],
        kali: ["\uf327", "#557c94"], parrot: ["\uf329", "#54deff"], deepin: ["\uf321", "#2ca7f8"], devuan: ["\uf307", "#7c8aa5"], raspbian: ["\uf315", "#c7053d"], tails: ["\uf343", "#a374c9"], mx: ["\uf33f", "#c8c8c8"], trisquel: ["\uf344", "#4f8fea"],
        fedora: ["\uf30a", "#51a2da"], nobara: ["\uf380", "#d0d0d0"], rhel: ["\uf316", "#ee0000"], centos: ["\uf304", "#a14f8c"], rocky: ["\uf32b", "#10b981"], almalinux: ["\uf31d", "#ff4649"], qubes: ["\uf342", "#5a8dee"],
        opensuse: ["\uf314", "#73ba25"], "opensuse-tumbleweed": ["\uf37d", "#35b9ab"], "opensuse-leap": ["\uf37e", "#73ba25"], suse: ["\uf314", "#73ba25"], sles: ["\uf314", "#73ba25"],
        nixos: ["\uf313", "#7ebae4"], guix: ["\uf325", "#ffbf00"], gentoo: ["\uf30d", "#a79fd8"], void: ["\uf32e", "#5fa37a"], alpine: ["\uf300", "#3a86c8"], postmarketos: ["\uf374", "#4bbf4b"], slackware: ["\uf318", "#7b8fe0"],
        solus: ["\uf32d", "#6d92d9"], mageia: ["\uf310", "#3aa0d8"], puppy: ["\uf341", "#a2aeb9"], freebsd: ["\uf30c", "#eb4034"], openbsd: ["\uf328", "#f2ca30"], linux: ["\uf31a", "#ffcc33"]
    })
    readonly property string key: [id].concat((fake ? "" : kv.ID_LIKE || "").toLowerCase().split(" ")).find(k => book[k] !== undefined) || "linux"
    readonly property string glyph: book[key][0]
    readonly property color tint: book[key][1]
}
