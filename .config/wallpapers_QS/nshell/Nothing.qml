import Quickshell
import Quickshell.Io
import QtQuick

// Те, що є лише в темі Nothing: світло Glyph по краях екрана й кругла матриця на столі. Вимикається в Win+I → Теми → «Nothing».
Scope {
    id: n
    GlyphLight { id: light }
    LazyLoader { id: mx; active: S.user["nothing.matrix"] !== false; GlyphMatrix {} }
    Connections { target: Sh; function onGlyphLevel(v) { light.meter(v) } function onGlyph(ev) { light.play(ev) } }
    IpcHandler {
        target: "glyph"
        function play(ev: string): void { light.play(ev) }                    // tools/sfx кличе разом зі звуком
        function level(percent: int): void { light.meter(percent / 100) }
        function toy(id: string): void { if (mx.item) mx.item.show(id) }
        function act(): void { if (mx.item) mx.item.act() }
        function timer(minutes: int): void { if (mx.item) { mx.item.sandMin = Math.max(1, Math.min(60, minutes)); mx.item.sandEnd = 0; mx.item.show("sand"); mx.item.act() } }
    }
}
