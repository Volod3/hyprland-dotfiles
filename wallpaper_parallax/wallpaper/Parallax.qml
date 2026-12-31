import Quickshell
import QtQuick

// settings.json -> parallax
// ZaZe0_NotO
Item {
    id: root

    required property var cfg
    required property var win

    property real cx: 0
    property real cy: 0

    anchors.fill: parent
    clip: true

    readonly property var layers: Array.isArray(cfg.layers) ? cfg.layers : []
    readonly property real strength: num(cfg.strength, 20)
    readonly property bool invert: cfg.invert === true
    readonly property int smoothMs: num(cfg.smoothMs, 150)

    property real nx: Math.max(-1, Math.min(1, ((cx - win.screen.x) / Math.max(1, win.screen.width)) * 2 - 1))
    property real ny: Math.max(-1, Math.min(1, ((cy - win.screen.y) / Math.max(1, win.screen.height)) * 2 - 1))
    Behavior on nx { NumberAnimation { duration: root.smoothMs; easing.type: Easing.OutCubic } }
    Behavior on ny { NumberAnimation { duration: root.smoothMs; easing.type: Easing.OutCubic } }

    function num(v, d) { return (typeof v === "number" && isFinite(v)) ? v : d; }

    function url(p) {
        if (p === undefined || p === null || p === "") return "";
        p = String(p);
        if (p.indexOf("://") !== -1 || p.startsWith("qrc:")) return p;
        if (p.startsWith("~/")) p = Quickshell.env("HOME") + p.slice(1);
        if (!p.startsWith("/")) p = Quickshell.shellPath(p);
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function hasAt(c) { return !!c && c.atLayer !== undefined; }
    function placeOf(c) { return hasAt(c) ? num(c.atLayer, 0) : num(c ? c.afterLayer : undefined, 0); }
    function zOf(c) { return placeOf(c) + (hasAt(c) ? 0.25 : 0.5) + num(c ? c.zOffset : undefined, 0); }
    function depthOf(c) {
        if (!c || c.parallax === false || layers.length === 0) return 0;
        const follow = num(c.followLayer, placeOf(c) + (hasAt(c) ? 0 : 0.5));
        const lo = Math.max(0, Math.min(layers.length - 1, Math.floor(follow)));
        const hi = Math.min(layers.length - 1, lo + 1);
        if (!hasDepth(lo) && !hasDepth(hi)) return (follow + 1) / layers.length;
        const t = Math.max(0, Math.min(1, follow - lo));
        return layerDepth(lo) * (1 - t) + layerDepth(hi) * t;
    }
    function hasDepth(i) { return !!layers[i] && typeof layers[i].depth === "number"; }
    // "depth" from parallax_generator, or just the order of layers
    function layerDepth(i) { return hasDepth(i) ? layers[i].depth : (i + 1) / layers.length; }

    // far layers are lazy, close ones run
    function dx(depth) { return (invert ? 1 : -1) * nx * strength * depth; }
    function dy(depth) { return (invert ? 1 : -1) * ny * strength * depth; }

    Repeater {
        model: root.layers.length

        Item {
            id: lay

            required property int index
            readonly property var opts: {
                const l = root.layers[index];
                return (typeof l === "string") ? ({ file: l }) : (l || ({}));
            }
            readonly property real depth: root.layerDepth(index)
            readonly property real speed: root.num(opts.speed, 0)
            property real scroll: 0

            z: index
            width: root.width + 2 * root.strength
            height: root.height + 2 * root.strength
            x: -root.strength + root.num(opts.x, 0) + root.dx(depth)
            y: -root.strength + root.num(opts.y, 0) + root.dy(depth)
            scale: root.num(opts.scale, 1)
            opacity: root.num(opts.opacity, 1)

            NumberAnimation on scroll {
                id: scrollAnim
                running: lay.speed !== 0 && lay.width > 0
                from: lay.speed > 0 ? 0 : lay.width
                to: lay.speed > 0 ? lay.width : 0
                duration: Math.max(1, Math.abs(lay.width / (lay.speed || 1)) * 1000)
                loops: Animation.Infinite
            }
            onSpeedChanged: { scroll = 0; if (scrollAnim.running) scrollAnim.restart(); }
            onWidthChanged: if (scrollAnim.running) scrollAnim.restart()

            Repeater {
                model: lay.speed === 0 ? 1 : 2

                Image {
                    required property int index
                    x: lay.scroll - index * lay.width
                    width: lay.width
                    height: lay.height

                    source: root.url(lay.opts.file)
                    fillMode: lay.opts.crop ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    cache: true
                }
            }
        }
    }
}
