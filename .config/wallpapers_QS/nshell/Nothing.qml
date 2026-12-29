import Quickshell
import Quickshell.Io
import QtQuick

// Те, що є лише в темі Nothing: світло Glyph по краях екрана й кругла матриця на столі. Вимикається в Win+I → Теми → «Nothing».
Scope {
    id: n
    GlyphLight { id: light }
    LazyLoader { id: mx; active: S.user["nothing.matrix"] !== false; GlyphMatrix {} }
    Connections { target: Sh; function onGlyphLevel(v) { n.level(v) } function onGlyph(ev) { n.play(ev) } }
    function play(ev) { light.play(ev); if (mx.item) mx.item.event(ev) }
    function level(v) { light.meter(v); if (mx.item) mx.item.meter(v) }
    IpcHandler {
        target: "glyph"
        function play(ev: string): void { n.play(ev) }                        // tools/sfx кличе разом зі звуком
        function level(percent: int): void { n.level(percent / 100) }
        function toy(id: string): void { if (mx.item) mx.item.show(id) }
        function act(): void { if (mx.item) mx.item.act() }
        function timer(minutes: int): void { if (mx.item) { mx.item.sandMin = Math.max(1, Math.min(60, minutes)); mx.item.sandEnd = 0; mx.item.show("sand"); mx.item.act() } }
    }
}
