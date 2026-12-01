import QtQuick
import QtQuick.Particles

// ═══════════════════════════════════════════════════════════════════
//  Снігопад (зимовий режим): три шари глибини — дрібний далекий, середній, великий близький, легкий вітер.
//  Snowfall { anchors.fill: parent; active: tc.winter; amount: tc.snow }   GPU-частинки, мишу не чіпає.
// ═══════════════════════════════════════════════════════════════════
Item {
    id: root
    property bool active: false
    property real amount: 0.6          // 0..1
    property real wind: 18             // px/с вбік
    property bool drift: true          // замет унизу
    property bool paused: false        // шпалери закриті вікнами / повноекранна програма — сніг замирає
    enabled: false
    opacity: active ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 1500 } }

    ParticleSystem { id: ps; running: root.visible; paused: root.paused }

    component Flakes: ImageParticle {
        system: ps
        source: Qt.resolvedUrl("flake_soft.png")
        color: "#ffffff"
        colorVariation: 0.04
        alpha: 0.9
        entryEffect: ImageParticle.Fade
    }
    Flakes { groups: ["far"];  alpha: 0.6 }
    Flakes { groups: ["mid"];  alpha: 0.85 }
    Flakes { groups: ["near"]; alpha: 0.95; source: Qt.resolvedUrl("flake_star.png")
             rotationVariation: 180; rotationVelocity: 25; rotationVelocityVariation: 30 }

    component Fall: Emitter {
        system: ps
        width: root.width + 200; x: -100; y: -30; height: 1
        enabled: root.visible
    }
    Fall {
        group: "far"
        emitRate: 22 * root.amount * root.width / 1920
        lifeSpan: 16000; size: 7; sizeVariation: 3
        velocity: AngleDirection { angle: 90; angleVariation: 8; magnitude: 70; magnitudeVariation: 20 }
    }
    Fall {
        group: "mid"
        emitRate: 14 * root.amount * root.width / 1920
        lifeSpan: 12000; size: 13; sizeVariation: 4
        velocity: AngleDirection { angle: 90; angleVariation: 10; magnitude: 105; magnitudeVariation: 30 }
    }
    Fall {
        group: "near"
        emitRate: 5 * root.amount * root.width / 1920
        lifeSpan: 9000; size: 20; sizeVariation: 6
        velocity: AngleDirection { angle: 90; angleVariation: 12; magnitude: 150; magnitudeVariation: 40 }
    }
    // гойдання й вітер
    Wander { system: ps; xVariance: 60; pace: 40; affectedParameter: Wander.Position }
    Gravity { system: ps; angle: 0; magnitude: root.wind * 0.3 }
    // зникають біля замету, а не за краєм екрана.
    // once + advancePosition:false — обов'язково: інакше Age щокадру скидав вік (сніжинка «застигала»
    // в зоні й не вмирала), а Wander її смикав — за години внизу накопичувались сотні тремтячих сніжинок.
    // Без замету Age не потрібен: сніг просто падає за край екрана.
    Age { system: ps; enabled: root.drift; once: true; advancePosition: false
          y: root.height - driftH.h * 0.6 - 10; width: root.width + 200; x: -100; height: 70; lifeLeft: 300 }

    // ── замет унизу: поволі наростає ──
    Item {
        id: driftH
        property real h: 0
        // під вікнами — на паузу (раніше 4 хв після кожного запуску шпалер екран перемальовувався 144 рази/с)
        NumberAnimation on h { running: root.visible && root.drift; paused: running && root.paused; from: 0; to: 46; duration: 240000; easing.type: Easing.OutQuad }
    }
    // намальовано ОДИН раз (повна висота); «наростання» — просто виїзд знизу (GPU, без перемальовування)
    Item {
        visible: root.drift && driftH.h > 0.5
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 66
        clip: true
        Canvas {
            id: driftCv
            width: parent.width; height: 66
            y: 66 - (driftH.h + 20)
            renderTarget: Canvas.Image
            onWidthChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                const c = getContext("2d"); c.reset()
                const W = width, H = height, h = 46
                c.beginPath(); c.moveTo(0, H)
                const n = 9
                for (let i = 0; i <= n; i++) {
                    const x = W * i / n
                    const y = 20 + (h - h * (0.55 + 0.45 * Math.sin(i * 1.7 + 0.6) * Math.sin(i * 0.9 + 2.1)))
                    if (i === 0) c.lineTo(x, y)
                    else { const px = W * (i - 0.5) / n; c.quadraticCurveTo(px, y - h * 0.25, x, y) }
                }
                c.lineTo(W, H); c.closePath()
                const g = c.createLinearGradient(0, 10, 0, H)
                g.addColorStop(0, "rgba(255,255,255,0.95)")
                g.addColorStop(0.5, "rgba(232,241,255,0.9)")
                g.addColorStop(1, "rgba(185,205,238,0.85)")
                c.fillStyle = g
                c.shadowColor = "rgba(140,180,255,0.4)"; c.shadowBlur = 8
                c.fill()
            }
        }
    }
}
