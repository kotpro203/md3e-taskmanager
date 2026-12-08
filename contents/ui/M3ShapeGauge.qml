import QtQuick

// Material 3 Expressive organic shape backdrop + circular progress ring.
Item {
    id: gauge

    // "cookie" | "clover" | "scallop" | "circle" | "ringOnly"
    property string shapeType: "circle"
    property real progress: 0
    property real strokeWidth: 6
    property color fillColor: "transparent"
    property color borderColor: "transparent"
    property real borderWidth: 0
    property color trackColor: "#333333"
    property color accentColor: "#8C63E6"
    property bool showRing: true

    property real animProgress: Math.max(0, Math.min(1, progress))

    Behavior on animProgress { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    Behavior on fillColor { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on borderColor { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on trackColor { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Behavior on accentColor { ColorAnimation { duration: 220; easing.type: Easing.OutCubic } }

    onAnimProgressChanged: canvas.requestPaint()
    onShapeTypeChanged: canvas.requestPaint()
    onStrokeWidthChanged: canvas.requestPaint()
    onFillColorChanged: canvas.requestPaint()
    onBorderColorChanged: canvas.requestPaint()
    onBorderWidthChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()
    onAccentColorChanged: canvas.requestPaint()
    onShowRingChanged: canvas.requestPaint()

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onAvailableChanged: if (available) requestPaint()

        function tracePolar(ctx, cx, cy, radius, lobes, amp, phase, steps) {
            const base = 1.0 - amp
            ctx.beginPath()
            for (let i = 0; i <= steps; i++) {
                const t = (i / steps) * Math.PI * 2
                const r = radius * (base + amp * Math.cos(lobes * (t - phase)))
                const x = cx + r * Math.cos(t)
                const y = cy + r * Math.sin(t)
                if (i === 0) ctx.moveTo(x, y)
                else ctx.lineTo(x, y)
            }
            ctx.closePath()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const cx = width / 2
            const cy = height / 2
            const radius = Math.max(4, Math.min(cx, cy) - 1)

            if (gauge.shapeType !== "ringOnly" && gauge.fillColor.a > 0.001) {
                ctx.fillStyle = gauge.fillColor
                const shapeR = radius - (gauge.borderWidth > 0 ? gauge.borderWidth * 0.5 : 0)
                if (gauge.shapeType === "cookie") {
                    tracePolar(ctx, cx, cy, shapeR, 10, 0.052, 0, 120)
                } else if (gauge.shapeType === "clover") {
                    tracePolar(ctx, cx, cy, shapeR, 4, 0.062, Math.PI / 4, 120)
                } else if (gauge.shapeType === "scallop") {
                    tracePolar(ctx, cx, cy, shapeR, 8, 0.06, 0, 96)
                } else {
                    ctx.beginPath()
                    ctx.arc(cx, cy, shapeR * 0.96, 0, Math.PI * 2)
                }
                ctx.fill()
                if (gauge.borderWidth > 0 && gauge.borderColor.a > 0.001) {
                    ctx.strokeStyle = gauge.borderColor
                    ctx.lineWidth = gauge.borderWidth
                    ctx.stroke()
                }
            }

            if (!gauge.showRing) return

            const sw = Math.max(2, Math.min(gauge.strokeWidth, radius * 0.22))
            let ringR
            if (gauge.shapeType === "ringOnly") {
                ringR = Math.max(4, radius - sw / 2 - 1)
            } else if (gauge.shapeType === "clover") {
                ringR = Math.max(4, radius * 0.80 - sw / 2)
            } else if (gauge.shapeType === "cookie" || gauge.shapeType === "scallop") {
                ringR = Math.max(4, radius * 0.82 - sw / 2)
            } else {
                ringR = Math.max(4, radius * 0.82 - sw / 2)
            }

            // Track circle
            ctx.beginPath()
            ctx.arc(cx, cy, ringR, 0, Math.PI * 2)
            ctx.strokeStyle = gauge.trackColor
            ctx.lineWidth = sw
            ctx.stroke()

            // Active progress arc with rounded caps
            const p = Math.max(0, Math.min(1, gauge.animProgress))
            if (p > 0.005) {
                const start = -Math.PI / 2
                ctx.beginPath()
                ctx.arc(cx, cy, ringR, start, start + Math.PI * 2 * p)
                ctx.strokeStyle = gauge.accentColor
                ctx.lineWidth = sw
                ctx.lineCap = "round"
                ctx.stroke()
            }
        }
    }
}
