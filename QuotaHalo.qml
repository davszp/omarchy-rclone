import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

// A remote's provider mark wrapped in its storage ring.
//
// The row's subtitle already says "2.22 GB of 16.1 GB"; this puts the same
// fact where the eye already is — on the icon — and encodes it twice, as a
// sweep and as WEIGHT: the ring thickens from 80% and again from 95%, so a drive
// about to refuse writes stands out before the subtitle is read. Not a colour:
// emphasis in this panel is weight (NOTES.md, gotcha 17).
//
// When the probe has not said (no probe yet, quota unknown, remote unreachable)
// no ring is drawn at all. No placeholder track either: a full-looking grey
// circle on a remote whose usage is unknown reads as "empty", which is a claim
// the probe never made. The mark alone is the honest picture.
//
// FLICKER NOTE — two Canvases, and neither repaints on a timer. The glow is
// painted once per colour and only its opacity breathes; the ring repaints only
// when the level or the palette changes. Driving a Canvas repaint from
// a per-frame value inside a list row re-rasterises every row sixty times a
// second and shows up as flicker on the icons — measured, on this shell.
Item {
  id: root

  property var probe: null            // Service.probes[name], or null
  property bool mounted: false
  property bool alert: false          // writes still queued, or the sign-in is dead
  property string providerType: ""
  property var siblingTypes: []
  property bool animate: true
  property color accent: Commons.Color.accent
  property color foreground: Commons.Color.popups.text

  readonly property real fraction: Model.quotaFraction(probe)
  readonly property string level: Model.quotaLevel(fraction)
  readonly property bool unreachable: probe ? probe.online === false : false

  // Ease the sweep so a fresh probe result glides rather than snaps. This DOES
  // repaint — but only while a real value is in transit, not forever.
  property real shownFraction: Math.max(0, fraction)
  Behavior on shownFraction {
    NumberAnimation { duration: 520; easing.type: Easing.OutCubic }
  }

  readonly property real ringWeight: level === "full" ? 5 : (level === "warn" ? 3.8 : 2.6)

  implicitWidth: Style.space(32)
  implicitHeight: Style.space(32)

  // ---- Glow -----------------------------------------------------------------
  // A mounted remote breathes slowly in the accent; one with something at
  // risk throbs faster in the foreground — weight, not hue, which is how this
  // panel marks "this matters" everywhere else.
  Canvas {
    id: glow
    anchors.fill: parent
    renderTarget: Canvas.Image
    renderStrategy: Canvas.Cooperative
    visible: root.mounted || root.alert
    opacity: 0.6

    property color glowColor: root.alert ? root.foreground : root.accent
    onGlowColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width, h = height
      if (w <= 0 || h <= 0) return
      var cx = w / 2, cy = h / 2
      var radius = Math.min(w, h) / 2 - 2
      if (radius <= 1) return
      var g = ctx.createRadialGradient(cx, cy, radius * 0.5, cx, cy, radius * 1.45)
      g.addColorStop(0, Util.alpha(glowColor, 0.30).toString())
      g.addColorStop(1, Util.alpha(glowColor, 0).toString())
      ctx.fillStyle = g
      ctx.fillRect(0, 0, w, h)
    }

    SequentialAnimation on opacity {
      running: root.animate && glow.visible
      loops: Animation.Infinite
      NumberAnimation {
        to: root.alert ? 1.0 : 0.85
        duration: root.alert ? 520 : 1900
        easing.type: Easing.InOutSine
      }
      NumberAnimation {
        to: root.alert ? 0.25 : 0.5
        duration: root.alert ? 520 : 1900
        easing.type: Easing.InOutSine
      }
    }
  }

  // Parked when still, rather than wherever the breath happened to stop.
  onAnimateChanged: if (!animate) glow.opacity = 0.6

  // ---- Ring -----------------------------------------------------------------
  Canvas {
    id: ring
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
      if (root.fraction < 0) return

      var cx = w / 2, cy = h / 2
      var radius = Math.min(w, h) / 2 - 3
      if (radius <= 1) return

      // Track: the free remainder, kept very low contrast.
      ctx.beginPath()
      ctx.arc(cx, cy, radius, 0, Math.PI * 2)
      ctx.lineWidth = 2.2
      ctx.strokeStyle = Util.alpha(root.foreground, 0.14).toString()
      ctx.stroke()

      var sweep = Math.PI * 2 * root.shownFraction
      if (sweep <= 0.001) return

      ctx.save()
      ctx.shadowColor = Util.alpha(root.accent, 0.45).toString()
      ctx.shadowBlur = 4
      ctx.beginPath()
      ctx.arc(cx, cy, radius, -Math.PI / 2, -Math.PI / 2 + sweep)
      ctx.lineWidth = root.ringWeight
      ctx.lineCap = "round"
      ctx.strokeStyle = root.accent.toString()
      ctx.stroke()
      ctx.restore()
    }
  }

  // Data-driven repaints only — never per frame.
  onShownFractionChanged: ring.requestPaint()
  onFractionChanged: ring.requestPaint()
  onAccentChanged: ring.requestPaint()
  onRingWeightChanged: ring.requestPaint()
  onForegroundChanged: ring.requestPaint()

  // The provider mark, centred inside the ring. Dimmed, not hidden, when the
  // probe says the remote cannot be reached: it is still configured.
  ProviderIcon {
    anchors.centerIn: parent
    type: root.providerType
    siblingTypes: root.siblingTypes
    iconSize: Style.font.icon
    color: root.foreground
    opacity: root.unreachable ? 0.45 : 1.0
    Behavior on opacity { NumberAnimation { duration: 180 } }
  }
}
