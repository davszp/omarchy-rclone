import QtQuick
import qs.Commons
import qs.Commons as Commons

// The recent past of throughput as a filled trace, newest at the right edge.
//
// The meter in the bandwidth row answers "how hard right now"; this answers
// "what has it been doing" — a burst that finished a minute ago is still on
// screen, and a stalled transfer reads as a line that has gone flat rather
// than a number that happens to be zero when you look.
//
// Repaints ONLY when a sample lands, which is once per poll, never per frame.
// The one moving part — the pulse on the leading edge while bytes flow — is a
// scene-graph scale/opacity animation on a plain Rectangle, so it costs no
// rasterisation. The Canvas is otherwise a still image.
Item {
  id: root

  property var samples: []          // bytes/sec, oldest first — Service.rateHistory
  property int capacity: 48         // how many samples span the full width
  property real fullScale: 1        // what the top edge means — Model.rateTraceScale
  property bool live: false         // bytes are moving: draw and pulse the head
  property bool animate: true
  property color accent: Commons.Color.accent
  property color foreground: Commons.Color.popups.text

  implicitHeight: Style.space(16)

  readonly property int count: Array.isArray(samples) ? samples.length : 0
  readonly property real inset: Style.space(2)
  readonly property real usableH: Math.max(1, height - inset * 2)

  // Where a sample sits. Newest is pinned to the right edge and the spacing
  // is fixed by `capacity`, so a young trace grows in from the right rather
  // than stretching to fill — spacing IS the time axis.
  function xAt(index) {
    var span = Math.max(1, capacity - 1)
    return width - inset - (count - 1 - index) * ((width - inset * 2) / span)
  }

  function yAt(value) {
    var frac = Math.max(0, Math.min(1, Number(value || 0) / Math.max(1, fullScale)))
    return height - inset - frac * usableH
  }

  readonly property real headX: count > 0 ? xAt(count - 1) : width - inset
  readonly property real headY: count > 0 ? yAt(samples[count - 1]) : height - inset

  Canvas {
    id: trace
    anchors.fill: parent
    renderTarget: Canvas.Image
    renderStrategy: Canvas.Cooperative

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width, h = height
      if (w <= 0 || h <= 0) return

      // Baseline: the idle line, so "flat" has something to be flat against.
      ctx.strokeStyle = Util.alpha(root.foreground, 0.16).toString()
      ctx.lineWidth = 1
      ctx.beginPath()
      ctx.moveTo(root.inset, h - root.inset + 0.5)
      ctx.lineTo(w - root.inset, h - root.inset + 0.5)
      ctx.stroke()

      if (root.count < 2) return

      ctx.beginPath()
      ctx.moveTo(root.xAt(0), h - root.inset)
      for (var i = 0; i < root.count; i++) ctx.lineTo(root.xAt(i), root.yAt(root.samples[i]))
      ctx.lineTo(root.xAt(root.count - 1), h - root.inset)
      ctx.closePath()
      var fill = ctx.createLinearGradient(0, root.inset, 0, h - root.inset)
      fill.addColorStop(0, Util.alpha(root.accent, 0.38).toString())
      fill.addColorStop(1, Util.alpha(root.accent, 0.04).toString())
      ctx.fillStyle = fill
      ctx.fill()

      ctx.beginPath()
      for (var j = 0; j < root.count; j++) {
        var x = root.xAt(j), y = root.yAt(root.samples[j])
        if (j === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
      }
      ctx.strokeStyle = root.accent.toString()
      ctx.lineWidth = 1.5
      ctx.lineJoin = "round"
      ctx.lineCap = "round"
      ctx.stroke()
    }
  }

  // Data-driven repaints only.
  onSamplesChanged: trace.requestPaint()
  onFullScaleChanged: trace.requestPaint()
  onCapacityChanged: trace.requestPaint()
  onAccentChanged: trace.requestPaint()
  onForegroundChanged: trace.requestPaint()

  // ---- The head -------------------------------------------------------------
  // A dot on the newest sample, and while bytes flow a ring that swells out of
  // it — the trace's way of saying "still moving" between polls.
  Rectangle {
    id: head
    visible: root.count > 0 && root.live
    width: Math.max(3, Style.space(4))
    height: width
    radius: width / 2
    x: root.headX - width / 2
    y: root.headY - height / 2
    color: root.accent

    Rectangle {
      anchors.centerIn: parent
      visible: root.animate
      width: parent.width * 2.8
      height: width
      radius: width / 2
      color: "transparent"
      border.width: 1
      border.color: root.accent
      opacity: 0

      SequentialAnimation on scale {
        running: root.animate && head.visible
        loops: Animation.Infinite
        NumberAnimation { from: 0.5; to: 1.4; duration: 1400; easing.type: Easing.OutCubic }
        NumberAnimation { from: 1.4; to: 0.5; duration: 0 }
      }
      SequentialAnimation on opacity {
        running: root.animate && head.visible
        loops: Animation.Infinite
        NumberAnimation { from: 0.85; to: 0.0; duration: 1400; easing.type: Easing.OutCubic }
        NumberAnimation { from: 0.0; to: 0.85; duration: 0 }
      }
    }
  }
}
