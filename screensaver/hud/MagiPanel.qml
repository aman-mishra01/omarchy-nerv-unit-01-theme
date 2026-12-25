import QtQuick

// MAGI supercomputer vote: BALTHASAR-2 on top, CASPER-3 left, MELCHIOR-1
// right. Each cycle a proposal is put to the three, they deliberate (orange
// flicker), then vote one by one: 承認 approve (EVA green) or 否決 reject
// (NERV red). Laid out in units of hud.u from a 360 x 330 design.
Item {
  id: magi

  property Item hud
  readonly property real u: hud.u
  property bool running: true

  width: 360 * u
  height: 330 * u

  // order: MELCHIOR-1, BALTHASAR-2, CASPER-3; 1 = approve
  readonly property var proposals: [
    { t: "STANDBY MODE / CONTINUE", v: [1, 1, 1] },
    { t: "UNIT-01 ACTIVATION TEST", v: [1, 0, 1] },
    { t: "SELF-DESTRUCT SEQUENCE", v: [0, 0, 0] },
    { t: "PILOT REST PERIOD / EXTEND", v: [1, 1, 0] },
    { t: "A.T. FIELD RECALIBRATION", v: [1, 1, 1] },
    { t: "POSITRON RIFLE / RECHARGE", v: [1, 0, 1] },
    { t: "WAKE THE PILOT", v: [0, 1, 0] }
  ]
  property int index: 0
  // 0 deliberating, 1..3 votes revealed, 4 resolved
  property int stage: 0
  readonly property var current: proposals[index % proposals.length]
  readonly property int approvals: current.v[0] + current.v[1] + current.v[2]
  readonly property bool approved: approvals >= 2

  function voteOf(member) { return stage > member ? current.v[member] : -1 }

  Timer {
    interval: magi.stage === 0 ? 2600 : (magi.stage < 4 ? 420 : 8200)
    running: magi.running
    repeat: true
    onTriggered: {
      if (magi.stage < 4) magi.stage++
      else { magi.index++; magi.stage = 0 }
    }
  }

  readonly property string mono: hud.mono
  readonly property string jp: hud.jp

  // ---- header -------------------------------------------------------------------
  Text {
    id: title
    text: "MAGI SYSTEM"
    font.family: magi.mono
    font.pixelSize: 17 * u
    font.bold: true
    font.letterSpacing: 3 * u
    color: hud.lilac
  }
  Text {
    anchors.right: parent.right
    anchors.baseline: title.baseline
    text: "CODE:" + (601 + magi.index * 37 % 300)
    font.family: magi.mono
    font.pixelSize: 11 * u
    color: hud.violet
  }
  Rectangle { y: 26 * u; width: parent.width; height: Math.max(1, u); color: hud.violet; opacity: 0.6 }

  Row {
    y: 38 * u
    spacing: 8 * u
    Rectangle {
      width: 40 * u; height: 18 * u; color: hud.orange
      Text { anchors.centerIn: parent; text: "提訴"; font.family: magi.jp; font.pixelSize: 12 * u; font.bold: true; color: "black" }
    }
    Text {
      text: magi.current.t
      font.family: magi.mono
      font.pixelSize: 13 * u
      color: hud.paper
      anchors.verticalCenter: parent.verticalCenter
    }
  }

  // ---- the three --------------------------------------------------------------
  Item {
    id: council
    y: 74 * u
    width: parent.width
    height: 196 * u

    // [x, y, w, h, cutCorner] in design units; cut: "b" bottom corners, "tr", "tl"
    readonly property var boxes: [
      { name: "MELCHIOR·1", x: 196, y: 104, w: 164, h: 92, cut: "tl" },
      { name: "BALTHASAR·2", x: 98, y: 0, w: 164, h: 86, cut: "b" },
      { name: "CASPER·3", x: 0, y: 104, w: 164, h: 92, cut: "tr" }
    ]

    Canvas {
      id: boxCanvas
      anchors.fill: parent
      property int stage: magi.stage
      property int idx: magi.index
      onStageChanged: requestPaint()
      onIdxChanged: requestPaint()
      onWidthChanged: requestPaint()

      function shape(ctx, b) {
        var s = magi.u, c = 22 * s
        var x = b.x * s, y = b.y * s, w = b.w * s, h = b.h * s
        ctx.beginPath()
        if (b.cut === "b") {
          ctx.moveTo(x, y); ctx.lineTo(x + w, y); ctx.lineTo(x + w, y + h - c)
          ctx.lineTo(x + w - c, y + h); ctx.lineTo(x + c, y + h); ctx.lineTo(x, y + h - c)
        } else if (b.cut === "tr") {
          ctx.moveTo(x, y); ctx.lineTo(x + w - c, y); ctx.lineTo(x + w, y + c)
          ctx.lineTo(x + w, y + h); ctx.lineTo(x, y + h)
        } else {
          ctx.moveTo(x + c, y); ctx.lineTo(x + w, y); ctx.lineTo(x + w, y + h)
          ctx.lineTo(x, y + h); ctx.lineTo(x, y + c)
        }
        ctx.closePath()
      }

      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        var s = magi.u
        // links between the three
        ctx.strokeStyle = Qt.rgba(hud.violet.r, hud.violet.g, hud.violet.b, 0.55)
        ctx.lineWidth = Math.max(1, s)
        ctx.beginPath()
        ctx.moveTo(180 * s, 86 * s); ctx.lineTo(180 * s, 104 * s)
        ctx.moveTo(164 * s, 150 * s); ctx.lineTo(196 * s, 150 * s)
        ctx.stroke()
        for (var i = 0; i < 3; i++) {
          var b = council.boxes[i]
          var v = magi.voteOf(i)
          var col = v === 1 ? hud.green : (v === 0 ? hud.red : hud.orange)
          shape(ctx, b)
          ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, v === -1 ? 0.10 : 0.22)
          ctx.fill()
          ctx.lineWidth = Math.max(1, 1.6 * s)
          ctx.strokeStyle = col
          ctx.stroke()
        }
      }
    }

    Repeater {
      model: 3
      Item {
        required property int index
        readonly property var b: council.boxes[index]
        readonly property int vote: magi.voteOf(index)
        x: b.x * magi.u
        y: b.y * magi.u
        width: b.w * magi.u
        height: b.h * magi.u

        Text {
          x: parent.b.cut === "tl" ? parent.width - width - 10 * magi.u : 10 * magi.u
          y: 7 * magi.u
          text: parent.b.name
          font.family: magi.mono
          font.pixelSize: 11 * magi.u
          font.bold: true
          font.letterSpacing: 1.5 * magi.u
          color: hud.paper
          opacity: 0.85
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.verticalCenter: parent.verticalCenter
          anchors.verticalCenterOffset: 9 * magi.u
          text: parent.vote === 1 ? "承認" : (parent.vote === 0 ? "否決" : "審議中")
          font.family: magi.jp
          font.pixelSize: (parent.vote === -1 ? 22 : 34) * magi.u
          font.weight: Font.Black
          color: parent.vote === 1 ? hud.green : (parent.vote === 0 ? hud.red : hud.orange)
          // hard flicker while the three deliberate
          opacity: parent.vote === -1 && (hud.frame >> 2) % 2 ? 0.3 : 1
        }
      }
    }

  }

  // ---- resolution -------------------------------------------------------------
  Rectangle { y: 282 * u; width: parent.width; height: Math.max(1, u); color: hud.violet; opacity: 0.6 }
  Row {
    y: 294 * u
    spacing: 8 * u
    Rectangle {
      width: 40 * u; height: 18 * u
      color: magi.stage < 4 ? hud.violet : (magi.approved ? hud.green : hud.red)
      Text { anchors.centerIn: parent; text: "決議"; font.family: magi.jp; font.pixelSize: 12 * u; font.bold: true; color: "black" }
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: magi.stage < 4 ? "DELIBERATING ..."
        : (magi.approved ? "APPROVED  " : "REJECTED  ") + magi.approvals + " : " + (3 - magi.approvals)
      font.family: magi.mono
      font.pixelSize: 13 * u
      font.bold: magi.stage === 4
      color: magi.stage < 4 ? hud.orange : (magi.approved ? hud.green : hud.red)
    }
  }
}
