import QtQuick
import qs.Commons
import qs.Commons as Commons

// The panel's hero: a cloud with the traffic drawn around it.
//
// Rings ping outward from the cloud while bytes are moving and slow to an idle
// breath while the daemon is merely up. Packets travel through the cloud in the
// direction the bytes are going — up for an upload, down for a download, both
// for a remote-to-remote copy — and travel faster the harder the link is being
// pushed. One pip orbits per mounted remote. When the daemon is down the whole
// field goes still and the cloud is the struck-out one.
//
// Motion is data, never decoration: every moving thing here answers a question
// the status line answers in words (is it up, is it busy, which way, how hard,
// how many mounted), so the eye gets it before the text is read.
//
// CPU NOTE — nothing here is painted per frame. The only Canvas is the glow
// behind the cloud, painted once per colour change; every moving part is a
// scene-graph item whose scale, position or opacity the compositor interpolates
// without rasterising anything. A hero that re-rasterised a Canvas per frame
// cost a third of a core on this shell; that mistake is not repeated here.
Item {
  id: root

  property bool running: false      // the rc daemon answers
  property bool active: false       // bytes are moving right now
  property int mountedCount: 0      // one orbiting pip each
  property real intensity: 0        // 0..1 — live rate against the cap, else the session peak
  property string direction: ""     // "up" | "down" | "both" | "" — see Model.flowDirection
  property bool animate: true       // the sizzle switch AND the panel being open
  property color accent: Commons.Color.accent
  property color foreground: Commons.Color.popups.text
  property string fontFamily: Style.font.family

  implicitWidth: Style.space(64)
  implicitHeight: Style.space(64)

  readonly property real cx: width / 2
  readonly property real cy: height / 2
  readonly property real maxR: Math.min(width, height) / 2
  readonly property real drive: Math.max(0, Math.min(1, Number(intensity) || 0))

  // Only the open, sizzling panel spends frames; a closed one costs nothing.
  readonly property bool moving: root.animate && root.running

  // Fast and bright under load, slow and faint at idle. Intensity shortens the
  // period, so a saturated link visibly pings faster than a trickle.
  readonly property int pingPeriod: active ? Math.round(2000 - 1100 * drive) : 3600
  readonly property real pingPeak: active ? 0.55 : 0.16

  // The cloud itself says which way. Sync for both directions at once, the
  // struck-out cloud for a daemon that does not answer.
  readonly property string glyph: {
    if (!running) return "󰅤"
    if (!active) return "󰅟"
    if (direction === "up") return "󰅧"
    if (direction === "down") return "󰅢"
    if (direction === "both") return "󰘿"
    return "󰅟"
  }

  // ---- Glow -------------------------------------------------------------
  // Painted once per colour or size change; only its opacity breathes.
  Canvas {
    id: glow
    anchors.fill: parent
    renderTarget: Canvas.Image
    renderStrategy: Canvas.Cooperative
    visible: root.running
    opacity: 0.5

    property color glowColor: root.accent
    onGlowColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width, h = height
      if (w <= 0 || h <= 0) return
      var r = root.maxR * 0.5
      var g = ctx.createRadialGradient(root.cx, root.cy, r * 0.4, root.cx, root.cy, r * 1.6)
      g.addColorStop(0, Util.alpha(glowColor, 0.30).toString())
      g.addColorStop(1, Util.alpha(glowColor, 0).toString())
      ctx.fillStyle = g
      ctx.fillRect(0, 0, w, h)
    }

    SequentialAnimation on opacity {
      running: root.moving
      loops: Animation.Infinite
      NumberAnimation {
        to: root.active ? 0.95 : 0.65
        duration: root.active ? 700 : 2200
        easing.type: Easing.InOutSine
      }
      NumberAnimation {
        to: root.active ? 0.40 : 0.32
        duration: root.active ? 700 : 2200
        easing.type: Easing.InOutSine
      }
    }
  }

  // Parked at a fixed strength when still, rather than wherever the breath
  // happened to stop.
  onMovingChanged: if (!moving) glow.opacity = 0.5

  // ---- Rings ------------------------------------------------------------
  // Three expanding rings, staggered by a third of the period. Pure scale and
  // opacity, so these cost nothing to move.
  Repeater {
    model: 3

    Rectangle {
      id: ping
      required property int index

      // Hidden, not just stopped, when still: a stopped ring stays drawn at
      // whatever size and strength it had reached.
      visible: root.moving
      width: root.maxR * 2 * 0.72
      height: width
      radius: width / 2
      x: root.cx - width / 2
      y: root.cy - height / 2
      color: "transparent"
      border.width: 2
      border.color: root.accent
      opacity: 0
      scale: 0.35

      SequentialAnimation {
        running: root.moving && ping.visible
        loops: Animation.Infinite

        PauseAnimation { duration: ping.index * root.pingPeriod / 3 }

        ParallelAnimation {
          NumberAnimation {
            target: ping; property: "scale"
            from: 0.35; to: 1.3
            duration: root.pingPeriod
            easing.type: Easing.OutQuad
          }
          SequentialAnimation {
            NumberAnimation {
              target: ping; property: "opacity"
              from: 0; to: root.pingPeak
              duration: root.pingPeriod * 0.25
            }
            NumberAnimation {
              target: ping; property: "opacity"
              to: 0
              duration: root.pingPeriod * 0.75
              easing.type: Easing.InQuad
            }
          }
        }
      }
    }
  }

  // ---- Packets ----------------------------------------------------------
  // Four dots crossing the cloud: rising into it for an upload, falling out
  // of it for a download, alternating when both are in flight. Nothing is
  // drawn for a transfer that names neither side — the rings already say
  // "busy", and a guessed direction would be a claim.
  Repeater {
    model: 4

    Rectangle {
      id: packet
      required property int index

      readonly property real lane: [-0.24, 0.12, -0.06, 0.26][index] * root.maxR
      readonly property bool goesUp: root.direction === "up"
        || (root.direction === "both" && index % 2 === 0)
      readonly property real nearY: root.cy - root.maxR * 0.12
      readonly property real farY: root.cy + root.maxR * 0.92
      readonly property real fromY: goesUp ? farY : nearY
      readonly property real toY: goesUp ? nearY : farY
      readonly property int travel: Math.round(1500 - 800 * root.drive)

      visible: root.moving && root.active && root.direction !== ""
      width: Math.max(3, Style.space(4))
      height: width
      radius: width / 2
      x: root.cx + lane - width / 2
      y: fromY
      color: root.accent
      opacity: 0

      SequentialAnimation {
        running: packet.visible
        loops: Animation.Infinite

        PauseAnimation { duration: packet.index * packet.travel / 4 }

        ParallelAnimation {
          NumberAnimation {
            target: packet; property: "y"
            from: packet.fromY; to: packet.toY
            duration: packet.travel
            easing.type: Easing.InOutSine
          }
          SequentialAnimation {
            NumberAnimation {
              target: packet; property: "opacity"
              from: 0; to: 0.9
              duration: packet.travel * 0.3
            }
            NumberAnimation {
              target: packet; property: "opacity"
              to: 0
              duration: packet.travel * 0.7
              easing.type: Easing.InQuad
            }
          }
        }
      }
    }
  }

  // ---- Orbiting mount pips ------------------------------------------------
  // One dot per mounted remote on a slowly turning carrier. Rotating the
  // container is a single transform however many pips there are.
  Item {
    id: orbit
    visible: root.running && root.mountedCount > 0
    width: root.maxR * 2 * 0.9
    height: width
    x: root.cx - width / 2
    y: root.cy - height / 2

    RotationAnimation on rotation {
      running: root.moving && orbit.visible
      loops: Animation.Infinite
      from: 0; to: 360
      duration: 16000
    }

    Repeater {
      model: Math.min(root.mountedCount, 6)

      Rectangle {
        required property int index
        readonly property real ang: (index / Math.min(root.mountedCount, 6)) * Math.PI * 2 - Math.PI / 2
        width: Math.max(3, Style.space(4))
        height: width
        radius: width / 2
        color: root.accent
        opacity: 0.8
        x: orbit.width / 2 + Math.cos(ang) * (orbit.width / 2 - width / 2) - width / 2
        y: orbit.height / 2 + Math.sin(ang) * (orbit.height / 2 - height / 2) - height / 2
      }
    }
  }

  // ---- The cloud ----------------------------------------------------------
  // A font glyph, like the bar icon and every provider mark in this panel:
  // rclone has no brand cloud of its own, and swapping glyphs is how the
  // hero says up / down / both / dead without drawing anything.
  Text {
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: root.glyph
    font.family: root.fontFamily
    font.pixelSize: Math.round(root.maxR * 1.05)
    color: root.running ? root.foreground : Util.alpha(root.foreground, 0.45)
    Behavior on color { ColorAnimation { duration: 180 } }
  }
}
