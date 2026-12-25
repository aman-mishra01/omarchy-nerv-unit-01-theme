import QtQuick

// EVA-01 synchro graph: three scrolling harmonics (pilot, EVA, sync), the
// synchro ratio, an A.T. field gauge and the pilot's status (away, since the
// screensaver is up). Laid out in units of hud.u from a 360 x 330 design.
Item {
  id: sync

  property Item hud
  readonly property real u: hud.u
  property bool running: true

  width: 360 * u
  height: 330 * u

  readonly property real t: hud.clock
  onTChanged: if (running) graph.requestPaint()
  readonly property real ratio: 41.3 + 7.5 * Math.sin(t / 9.0) + 2.2 * Math.sin(t / 2.3)
  readonly property int field: Math.round(7 + 3 * Math.sin(t / 5.0))


  readonly property string mono: hud.mono
  readonly property string jp: hud.jp

  Text {
    id: title
    text: "EVA-01 SYNCHRO GRAPH"
    font.family: sync.mono
    font.pixelSize: 17 * u
    font.bold: true
    font.letterSpacing: 2 * u
    color: hud.lilac
  }
  Text {
    anchors.right: parent.right
    anchors.baseline: title.baseline
    text: "TEST TYPE-01"
    font.family: sync.mono
    font.pixelSize: 11 * u
    color: hud.violet
  }
  Rectangle { y: 26 * u; width: parent.width; height: Math.max(1, u); color: hud.violet; opacity: 0.6 }

  Canvas {
    id: graph
    y: 38 * u
    width: parent.width
    height: 140 * u

    // Each harmonic is two strokes: a wide faint one for the glow, then the
    // line itself. (Canvas shadowBlur is painted on the CPU and is far too
    // slow to run 20 times a second.)
    function wave(ctx, col, amp, k, speed, phase, wobble) {
      var w = width, h = height, mid = h / 2, s = sync.u
      ctx.beginPath()
      for (var x = 0; x <= w; x += 4) {
        var p = x / w
        var y = mid + amp * h * (Math.sin(p * k + sync.t * speed + phase)
          + wobble * Math.sin(p * k * 3.1 - sync.t * speed * 1.7 + phase * 2))
        if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
      }
      ctx.lineWidth = 6 * s
      ctx.strokeStyle = Qt.rgba(col.r, col.g, col.b, 0.16)
      ctx.stroke()
      ctx.lineWidth = Math.max(1, 1.6 * s)
      ctx.strokeStyle = col
      ctx.stroke()
    }

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width, h = height, s = sync.u
      ctx.fillStyle = Qt.rgba(0.04, 0.02, 0.09, 0.85)
      ctx.fillRect(0, 0, w, h)
      // grid
      ctx.lineWidth = 1
      ctx.strokeStyle = Qt.rgba(hud.violet.r, hud.violet.g, hud.violet.b, 0.22)
      ctx.beginPath()
      for (var gx = 0; gx <= 12; gx++) { ctx.moveTo(Math.round(gx * w / 12) + 0.5, 0); ctx.lineTo(Math.round(gx * w / 12) + 0.5, h) }
      for (var gy = 0; gy <= 6; gy++) { ctx.moveTo(0, Math.round(gy * h / 6) + 0.5); ctx.lineTo(w, Math.round(gy * h / 6) + 0.5) }
      ctx.stroke()
      ctx.strokeStyle = Qt.rgba(hud.violet.r, hud.violet.g, hud.violet.b, 0.5)
      ctx.beginPath(); ctx.moveTo(0, h / 2 + 0.5); ctx.lineTo(w, h / 2 + 0.5); ctx.stroke()
      // harmonics: drift together as the ratio rises
      var spread = 1.2 - (sync.ratio - 30) / 30
      ctx.lineJoin = "round"
      wave(ctx, hud.orange, 0.20, 9, 1.6, 0, 0.18)
      wave(ctx, hud.lilac, 0.26, 9, 1.6, 0.9 * spread, 0.25)
      wave(ctx, hud.green, 0.32, 9, 1.6, 1.8 * spread, 0.12)
      // sweep cursor
      var cx = (sync.t * 60 * s) % w
      ctx.fillStyle = Qt.rgba(hud.green.r, hud.green.g, hud.green.b, 0.18)
      ctx.fillRect(cx, 0, 2 * s, h)
    }
  }

  // legend
  Row {
    y: 184 * u
    spacing: 16 * u
    Repeater {
      model: [["PILOT", hud.green], ["EVA-01", hud.lilac], ["SYNC", hud.orange]]
      Row {
        required property var modelData
        spacing: 6 * sync.u
        Rectangle { width: 14 * sync.u; height: 3 * sync.u; color: parent.modelData[1]; anchors.verticalCenter: parent.verticalCenter }
        Text { text: parent.modelData[0]; font.family: sync.mono; font.pixelSize: 10 * sync.u; color: hud.paper; opacity: 0.75 }
      }
    }
  }

  // ratio
  Text {
    y: 206 * u
    text: "SYNCHRO RATIO"
    font.family: sync.mono
    font.pixelSize: 11 * u
    font.letterSpacing: 1.5 * u
    color: hud.lilac
  }
  Text {
    id: ratioText
    y: 218 * u
    text: sync.ratio.toFixed(1)
    font.family: sync.mono
    font.pixelSize: 36 * u
    font.bold: true
    color: hud.green
  }
  Text {
    anchors.left: ratioText.right
    anchors.leftMargin: 4 * u
    anchors.baseline: ratioText.baseline
    text: "%"
    font.family: sync.mono
    font.pixelSize: 18 * u
    color: hud.green
  }

  // A.T. field gauge
  Column {
    x: 176 * u
    y: 206 * u
    spacing: 6 * u
    Text {
      text: "A.T. FIELD  DEPLOYED"
      font.family: sync.mono
      font.pixelSize: 11 * u
      font.letterSpacing: 1.5 * u
      color: hud.lilac
    }
    Row {
      spacing: 3 * u
      Repeater {
        model: 10
        Rectangle {
          required property int index
          width: 15 * sync.u
          height: 26 * sync.u
          color: index < sync.field ? hud.violet : "transparent"
          border.width: Math.max(1, sync.u)
          border.color: index < sync.field ? hud.lilac : Qt.rgba(hud.violet.r, hud.violet.g, hud.violet.b, 0.45)
        }
      }
    }
  }

  // pilot
  Rectangle { y: 282 * u; width: parent.width; height: Math.max(1, u); color: hud.violet; opacity: 0.6 }
  Row {
    y: 294 * u
    spacing: 8 * u
    Rectangle {
      width: 54 * u; height: 18 * u; color: hud.orange
      Text { anchors.centerIn: parent; text: "PILOT"; font.family: sync.mono; font.pixelSize: 11 * u; font.bold: true; color: "black" }
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: "AWAY FROM TERMINAL"
      font.family: sync.mono
      font.pixelSize: 13 * u
      color: hud.orange
      opacity: 0.35 + 0.65 * hud.pulse(1.8)
    }
  }
}
