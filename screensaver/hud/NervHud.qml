import QtQuick
import Quickshell.Io

// NERV // Unit-01 screensaver HUD (nerv-unit-01 theme, Dec 25 2026).
//
// Drawn full screen by shell.qml, one per monitor. Everything sits in a
// 1536 x 864 design box (1920x1080 at scale 1.25) scaled by u and centred,
// so nothing is cut off or overlaps at any resolution. Evangelion colours
// only: Unit-01 violet/lilac, EVA green, NERV orange, NERV red for alerts.
//
// Pieces: EVA internal-power style 7-segment clock with real battery and
// charger state, MAGI vote, EVA-01 synchro graph, status strip, ticker,
// and an EVA title card every 75 s. The whole HUD drifts a few pixels now
// and then so nothing burns in.
Item {
  id: hud

  property bool running: true
  // Set by the preview script to freeze a stage for a screenshot.
  property bool showCard: false

  readonly property real u: Math.max(0.5, Math.min(width / 1536, height / 864))

  readonly property color bg: "#040208"
  readonly property color violet: "#8F6BF2"
  readonly property color deepViolet: "#6A35B8"
  readonly property color lilac: "#B194FA"
  readonly property color paleLilac: "#C9B8F8"
  readonly property color green: "#9EF01A"
  readonly property color orange: "#FB8C2A"
  readonly property color red: "#F0384F"
  readonly property color paper: "#E6DEF2"

  readonly property string mono: "JetBrainsMono Nerd Font"
  readonly property string jp: "Noto Sans CJK JP"
  readonly property string serifJp: "Noto Serif CJK JP"
  readonly property string serif: "Noto Serif Display"

  // ---- live data --------------------------------------------------------------
  property date now: new Date()
  property real startedAt: Date.now()
  property int awaySeconds: 0
  property int battery: -1
  property string batteryStatus: ""
  property bool onMains: false
  property real uptime: 0
  property string load: "--"

  readonly property bool lowPower: battery >= 0 && battery <= 15 && !onMains

  // One clock drives every moving part at ~30 fps. Qt Quick redraws the whole
  // screen whenever anything changes, so free-running Animations would redraw
  // it 60 times a second; this halves the CPU and GPU the screensaver uses.
  property real clock: 0
  property int frame: 0
  function pulse(period) { return 0.5 + 0.5 * Math.cos(clock * 2 * Math.PI / period) }
  Timer {
    interval: 33
    repeat: true
    running: hud.running
    onTriggered: {
      hud.frame++
      hud.clock = (Date.now() - hud.startedAt) / 1000
    }
  }

  function pad2(n) { return (n < 10 ? "0" : "") + n }
  function hms(sec) {
    sec = Math.max(0, Math.floor(sec))
    return pad2(Math.floor(sec / 3600)) + ":" + pad2(Math.floor(sec / 60) % 60) + ":" + pad2(sec % 60)
  }

  Timer {
    interval: 1000
    repeat: true
    running: hud.running
    triggeredOnStart: true
    onTriggered: {
      hud.now = new Date()
      hud.awaySeconds = (Date.now() - hud.startedAt) / 1000
    }
  }

  Process {
    id: powerProbe
    command: ["sh", "-c", "for p in /sys/class/power_supply/*; do t=$(cat $p/type 2>/dev/null); case $t in Mains) echo mains $(cat $p/online 2>/dev/null);; Battery) echo bat $(cat $p/capacity 2>/dev/null) $(cat $p/status 2>/dev/null);; esac; done"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var mains = false, level = -1, status = ""
        var lines = String(text || "").trim().split("\n")
        for (var i = 0; i < lines.length; i++) {
          var f = lines[i].trim().split(/\s+/)
          if (f[0] === "mains" && f[1] === "1") mains = true
          if (f[0] === "bat" && level < 0) { level = parseInt(f[1]); status = f[2] || "" }
        }
        hud.onMains = mains || status === "Charging" || status === "Full"
        hud.battery = isNaN(level) ? -1 : level
        hud.batteryStatus = status
      }
    }
  }
  Timer {
    interval: 20000
    repeat: true
    running: hud.running
    triggeredOnStart: true
    onTriggered: if (!powerProbe.running) powerProbe.running = true
  }

  Process {
    id: sysProbe
    command: ["cat", "/proc/uptime", "/proc/loadavg"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var lines = String(text || "").trim().split("\n")
        hud.uptime = parseFloat(lines[0]) || 0
        if (lines.length > 1) hud.load = lines[1].split(" ")[0]
      }
    }
  }
  Timer {
    interval: 5000
    repeat: true
    running: hud.running
    triggeredOnStart: true
    onTriggered: if (!sysProbe.running) sysProbe.running = true
  }

  // ---- background ---------------------------------------------------------------
  Rectangle { anchors.fill: parent; color: hud.bg }

  Canvas {
    id: backdrop
    anchors.fill: parent
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width, h = height, s = hud.u
      // central violet glow
      var g = ctx.createRadialGradient(w / 2, h * 0.45, 0, w / 2, h * 0.45, Math.max(w, h) * 0.62)
      g.addColorStop(0, Qt.rgba(0.42, 0.21, 0.72, 0.11))
      g.addColorStop(0.55, Qt.rgba(0.20, 0.08, 0.36, 0.04))
      g.addColorStop(1, Qt.rgba(0, 0, 0, 0))
      ctx.fillStyle = g
      ctx.fillRect(0, 0, w, h)
      // hex grid
      var r = 30 * s, hw = Math.sqrt(3) * r
      ctx.lineWidth = 1
      ctx.strokeStyle = Qt.rgba(hud.violet.r, hud.violet.g, hud.violet.b, 0.07)
      ctx.beginPath()
      for (var row = -1; row * r * 1.5 < h + r; row++) {
        for (var col = -1; col * hw < w + hw; col++) {
          var cx = col * hw + (row % 2 ? hw / 2 : 0), cy = row * r * 1.5
          for (var k = 0; k < 6; k++) {
            var a = Math.PI / 180 * (60 * k - 30)
            var x = cx + r * Math.cos(a), y = cy + r * Math.sin(a)
            if (k === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
          }
          ctx.closePath()
        }
      }
      ctx.stroke()
      // vignette
      var v = ctx.createRadialGradient(w / 2, h / 2, Math.min(w, h) * 0.35, w / 2, h / 2, Math.max(w, h) * 0.75)
      v.addColorStop(0, Qt.rgba(0, 0, 0, 0))
      v.addColorStop(1, Qt.rgba(0, 0, 0, 0.75))
      ctx.fillStyle = v
      ctx.fillRect(0, 0, w, h)
    }
  }

  // ---- design box ---------------------------------------------------------------
  Item {
    id: design
    width: 1536 * hud.u
    height: 864 * hud.u
    // anti burn-in: the HUD wanders a few whole pixels over minutes
    x: Math.round((hud.width - width) / 2 + 10 * hud.u * Math.sin(hud.clock / 97))
    y: Math.round((hud.height - height) / 2 + 8 * hud.u * Math.sin(hud.clock / 131))
    opacity: 0

    // rotating target rings behind the clock
    Item {
      x: 768 * hud.u - width / 2
      y: 365 * hud.u - height / 2
      width: 640 * hud.u
      height: 640 * hud.u

      Canvas {
        id: outerRing
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var s = hud.u, c = width / 2
          ctx.translate(c, c)
          ctx.lineWidth = Math.max(1, s)
          ctx.strokeStyle = Qt.rgba(hud.violet.r, hud.violet.g, hud.violet.b, 0.35)
          ctx.beginPath(); ctx.arc(0, 0, 300 * s, 0, Math.PI * 2); ctx.stroke()
          ctx.beginPath()
          for (var d = 0; d < 360; d += 2) {
            var a = d * Math.PI / 180, inner = (d % 10 === 0 ? 288 : 294) * s
            ctx.moveTo(Math.cos(a) * inner, Math.sin(a) * inner)
            ctx.lineTo(Math.cos(a) * 300 * s, Math.sin(a) * 300 * s)
          }
          ctx.stroke()
          ctx.strokeStyle = Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.55)
          ctx.lineWidth = 3 * s
          ctx.beginPath(); ctx.arc(0, 0, 310 * s, -0.35, 0.35); ctx.stroke()
          ctx.beginPath(); ctx.arc(0, 0, 310 * s, Math.PI - 0.35, Math.PI + 0.35); ctx.stroke()
        }
        rotation: hud.clock * 2
      }
      Canvas {
        id: innerRing
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var s = hud.u, c = width / 2
          ctx.translate(c, c)
          ctx.lineWidth = 2 * s
          ctx.strokeStyle = Qt.rgba(hud.lilac.r, hud.lilac.g, hud.lilac.b, 0.22)
          for (var i = 0; i < 24; i++) {
            var a0 = i * Math.PI / 12
            ctx.beginPath(); ctx.arc(0, 0, 276 * s, a0, a0 + Math.PI / 18); ctx.stroke()
          }
          ctx.strokeStyle = Qt.rgba(hud.green.r, hud.green.g, hud.green.b, 0.45)
          ctx.lineWidth = 2 * s
          ctx.beginPath(); ctx.arc(0, 0, 262 * s, Math.PI * 0.5 - 0.5, Math.PI * 0.5 + 0.5); ctx.stroke()
          ctx.beginPath(); ctx.arc(0, 0, 262 * s, Math.PI * 1.5 - 0.5, Math.PI * 1.5 + 0.5); ctx.stroke()
        }
        rotation: -hud.clock * 360 / 95
      }
    }

    // corner brackets
    Repeater {
      model: 4
      Item {
        required property int index
        readonly property bool atRight: index % 2 === 1
        readonly property bool atBottom: index >= 2
        width: 34 * hud.u
        height: 34 * hud.u
        x: atRight ? (1536 - 28) * hud.u - width : 28 * hud.u
        y: atBottom ? (864 - 28) * hud.u - height : 28 * hud.u
        Rectangle { width: parent.width; height: 3 * hud.u; color: hud.orange; y: parent.atBottom ? parent.height - height : 0 }
        Rectangle { width: 3 * hud.u; height: parent.height; color: hud.orange; x: parent.atRight ? parent.width - width : 0 }
      }
    }

    // ---- header left ------------------------------------------------------------
    Row {
      x: 66 * hud.u
      y: 44 * hud.u
      spacing: 16 * hud.u
      Text {
        id: nervWord
        text: "NERV"
        font.family: hud.serif
        font.pixelSize: 54 * hud.u
        font.weight: Font.Black
        color: hud.orange
        transform: Scale { xScale: 0.9 }
      }
      Column {
        anchors.verticalCenter: nervWord.verticalCenter
        spacing: 2 * hud.u
        Text { text: "特務機関ネルフ"; font.family: hud.jp; font.pixelSize: 16 * hud.u; font.weight: Font.Bold; color: hud.lilac }
        Text { text: "SPECIAL AGENCY NERV"; font.family: hud.mono; font.pixelSize: 11 * hud.u; font.letterSpacing: 2.5 * hud.u; color: hud.violet }
      }
    }
    Row {
      x: 66 * hud.u
      y: 112 * hud.u
      spacing: 10 * hud.u
      Rectangle {
        width: 9 * hud.u; height: 9 * hud.u; radius: width / 2
        color: hud.green
        anchors.verticalCenter: parent.verticalCenter
        opacity: 0.15 + 0.85 * hud.pulse(1.4)
      }
      Text {
        text: "CENTRAL DOGMA  //  MAGI TERMINAL 01  //  STANDBY"
        font.family: hud.mono
        font.pixelSize: 12 * hud.u
        font.letterSpacing: 1.5 * hud.u
        color: hud.green
      }
    }

    // ---- header right -----------------------------------------------------------
    Column {
      x: (1536 - 66) * hud.u - width
      y: 42 * hud.u
      spacing: 3 * hud.u
      Text {
        anchors.right: parent.right
        text: Qt.formatDate(hud.now, "yyyy.MM.dd")
        font.family: hud.mono
        font.pixelSize: 32 * hud.u
        font.bold: true
        color: hud.paper
      }
      Text {
        anchors.right: parent.right
        text: ["日曜日", "月曜日", "火曜日", "水曜日", "木曜日", "金曜日", "土曜日"][hud.now.getDay()]
          + "  " + Qt.formatDate(hud.now, "dddd").toUpperCase()
        font.family: hud.jp
        font.pixelSize: 14 * hud.u
        font.weight: Font.Bold
        color: hud.lilac
      }
      Text {
        anchors.right: parent.right
        text: "TOKYO-3  //  GEOFRONT"
        font.family: hud.mono
        font.pixelSize: 11 * hud.u
        font.letterSpacing: 2 * hud.u
        color: hud.violet
      }
    }

    // rule with ticks
    Item {
      x: 66 * hud.u
      y: 146 * hud.u
      width: (1536 - 132) * hud.u
      height: 8 * hud.u
      Rectangle { width: parent.width; height: Math.max(1, hud.u); color: hud.violet; opacity: 0.55 }
      Repeater {
        model: 41
        Rectangle {
          required property int index
          x: index * (parent.width - width) / 40
          width: Math.max(1, hud.u)
          height: (index % 5 === 0 ? 8 : 4) * hud.u
          color: hud.violet
          opacity: 0.55
        }
      }
      Rectangle { x: parent.width / 2 - width / 2; y: -2 * hud.u; width: 90 * hud.u; height: 4 * hud.u; color: hud.orange }
    }

    // ---- side panels --------------------------------------------------------------
    MagiPanel {
      hud: hud
      x: 66 * hud.u
      y: 200 * hud.u
      running: hud.running
    }
    SyncPanel {
      hud: hud
      x: (1536 - 66) * hud.u - width
      y: 200 * hud.u
      running: hud.running
    }

    // ---- the clock: EVA internal-power display -----------------------------------
    Rectangle {
      id: clockBox
      x: 768 * hud.u - width / 2
      y: 210 * hud.u
      width: 560 * hud.u
      height: 310 * hud.u
      color: Qt.rgba(0, 0, 0, 0.82)
      border.width: 2 * hud.u
      border.color: hud.orange

      Rectangle {
        anchors.fill: parent
        anchors.margins: 6 * hud.u
        color: "transparent"
        border.width: Math.max(1, hud.u)
        border.color: Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.35)
      }

      // power source lamps
      Row {
        x: 22 * hud.u
        y: 20 * hud.u
        spacing: 8 * hud.u
        Repeater {
          model: [
            { jp: "内部電源", en: "INTERNAL", lit: !hud.onMains, col: hud.lowPower ? hud.red : hud.orange },
            { jp: "外部電源", en: "EXTERNAL", lit: hud.onMains, col: hud.green }
          ]
          Rectangle {
            required property var modelData
            width: 96 * hud.u
            height: 40 * hud.u
            color: modelData.lit ? modelData.col : "transparent"
            border.width: Math.max(1, 1.5 * hud.u)
            border.color: modelData.lit ? modelData.col : Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.3)
            Column {
              anchors.centerIn: parent
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: parent.parent.modelData.jp
                font.family: hud.jp; font.pixelSize: 13 * hud.u; font.weight: Font.Black
                color: parent.parent.modelData.lit ? "black" : Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.4)
              }
              Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: parent.parent.modelData.en
                font.family: hud.mono; font.pixelSize: 9 * hud.u; font.bold: true; font.letterSpacing: 1.5 * hud.u
                color: parent.parent.modelData.lit ? "black" : Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.4)
              }
            }
          }
        }
      }
      Column {
        x: parent.width - width - 22 * hud.u
        y: 18 * hud.u
        Text {
          anchors.right: parent.right
          text: "現在時刻"
          font.family: hud.serifJp; font.pixelSize: 22 * hud.u; font.weight: Font.Black
          color: hud.orange
        }
        Text {
          anchors.right: parent.right
          text: "LOCAL TIME  //  " + Qt.formatTime(hud.now, "t")
          font.family: hud.mono; font.pixelSize: 9 * hud.u; font.letterSpacing: 1.5 * hud.u
          color: Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.75)
        }
      }

      // digits
      Item {
        id: digits
        x: (parent.width - width) / 2
        y: 66 * hud.u
        width: bigSeg.width + smallSeg.width - 6 * hud.u
        height: bigSeg.height
        SegDisplay {
          id: bigSeg
          text: Qt.formatTime(hud.now, "HH:mm")
          digitHeight: 118 * hud.u
          color: hud.orange
        }
        SegDisplay {
          id: smallSeg
          x: bigSeg.width - 6 * hud.u
          y: bigSeg.height - height - (bigSeg.pad - pad)
          text: Qt.formatTime(hud.now, "ss")
          digitHeight: 56 * hud.u
          color: hud.orange
          glow: digitHeight * 0.2
        }
      }

      // mode lamps
      Row {
        x: 22 * hud.u
        y: 222 * hud.u
        spacing: 6 * hud.u
        Repeater {
          model: ["STOP", "SLOW", "NORMAL", "RACING"]
          Rectangle {
            required property string modelData
            readonly property bool lit: modelData === "SLOW"
            width: 66 * hud.u
            height: 22 * hud.u
            color: lit ? hud.green : "transparent"
            border.width: Math.max(1, hud.u)
            border.color: lit ? hud.green : Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.3)
            Text {
              anchors.centerIn: parent
              text: parent.modelData
              font.family: hud.mono; font.pixelSize: 10 * hud.u; font.bold: true; font.letterSpacing: 1 * hud.u
              color: parent.lit ? "black" : Qt.rgba(hud.orange.r, hud.orange.g, hud.orange.b, 0.4)
            }
          }
        }
      }
      Text {
        x: parent.width - width - 22 * hud.u
        y: 224 * hud.u
        text: hud.lowPower ? "活動限界 間近" : "待機モード"
        font.family: hud.jp; font.pixelSize: 14 * hud.u; font.weight: Font.Black
        color: hud.lowPower ? hud.red : hud.green
      }

      // main energy bar
      Item {
        x: 22 * hud.u
        y: 260 * hud.u
        width: parent.width - 44 * hud.u
        height: 28 * hud.u
        Text {
          id: energyLabel
          anchors.verticalCenter: parent.verticalCenter
          text: "MAIN ENERGY"
          font.family: hud.mono; font.pixelSize: 10 * hud.u; font.bold: true; font.letterSpacing: 1.5 * hud.u
          color: hud.lilac
        }
        Text {
          id: energyValue
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: hud.battery < 0 ? "-- %" : hud.battery + " %"
          font.family: hud.mono; font.pixelSize: 15 * hud.u; font.bold: true
          color: energyRow.col
        }
        Row {
          id: energyRow
          readonly property color col: hud.lowPower ? hud.red : (hud.battery >= 0 && hud.battery <= 30 ? hud.orange : hud.green)
          readonly property int cells: 20
          readonly property int lit: hud.battery < 0 ? 0 : Math.ceil(hud.battery / 100 * cells)
          anchors.left: energyLabel.right
          anchors.leftMargin: 12 * hud.u
          anchors.right: energyValue.left
          anchors.rightMargin: 12 * hud.u
          anchors.verticalCenter: parent.verticalCenter
          spacing: 3 * hud.u
          Repeater {
            model: energyRow.cells
            Rectangle {
              required property int index
              width: (energyRow.width - (energyRow.cells - 1) * energyRow.spacing) / energyRow.cells
              height: 14 * hud.u
              color: index < energyRow.lit ? energyRow.col : Qt.rgba(energyRow.col.r, energyRow.col.g, energyRow.col.b, 0.12)
            }
          }
        }
      }
    }

    // ---- status strip -------------------------------------------------------------
    Row {
      x: 66 * hud.u
      y: 572 * hud.u
      spacing: 12 * hud.u
      Repeater {
        model: [
          { k: "ANGEL DETECTION", v: "NEGATIVE", col: hud.green },
          { k: "STANDBY FOR", v: hud.hms(hud.awaySeconds), col: hud.orange },
          { k: "SYSTEM UPTIME", v: hud.hms(hud.uptime), col: hud.lilac },
          { k: "MAGI LOAD", v: hud.load, col: hud.lilac },
          { k: "POWER", v: hud.onMains ? "EXTERNAL" : (hud.lowPower ? "CRITICAL" : "INTERNAL"),
            col: hud.onMains ? hud.green : (hud.lowPower ? hud.red : hud.orange) }
        ]
        Rectangle {
          required property var modelData
          width: ((1536 - 132) * hud.u - 4 * 12 * hud.u) / 5
          height: 58 * hud.u
          color: Qt.rgba(0.04, 0.02, 0.09, 0.8)
          border.width: Math.max(1, hud.u)
          border.color: Qt.rgba(hud.violet.r, hud.violet.g, hud.violet.b, 0.5)
          Rectangle { width: 4 * hud.u; height: parent.height; color: parent.modelData.col }
          Column {
            x: 18 * hud.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * hud.u
            Text {
              text: parent.parent.modelData.k
              font.family: hud.mono; font.pixelSize: 10 * hud.u; font.letterSpacing: 1.5 * hud.u
              color: hud.violet
            }
            Text {
              text: parent.parent.modelData.v
              font.family: hud.mono; font.pixelSize: 19 * hud.u; font.bold: true
              color: parent.parent.modelData.col
            }
          }
        }
      }
    }

    // ---- resume hint --------------------------------------------------------------
    Text {
      x: 768 * hud.u - width / 2
      y: 680 * hud.u
      text: "—  PRESS ANY KEY TO RESUME  —"
      font.family: hud.mono
      font.pixelSize: 13 * hud.u
      font.letterSpacing: 4 * hud.u
      color: hud.green
      opacity: 0.25 + 0.7 * hud.pulse(2.8)
    }

    // ---- ticker -------------------------------------------------------------------
    Item {
      x: 66 * hud.u
      y: 736 * hud.u
      width: (1536 - 132) * hud.u
      height: 30 * hud.u
      clip: true
      Rectangle { width: parent.width; height: Math.max(1, hud.u); color: hud.violet; opacity: 0.5 }
      Rectangle { y: parent.height - height; width: parent.width; height: Math.max(1, hud.u); color: hud.violet; opacity: 0.5 }
      Text {
        id: tick
        x: tick.width > 0 ? -((hud.clock * 60 * hud.u) % tick.width) : 0
        anchors.verticalCenter: parent.verticalCenter
        text: "GOD'S IN HIS HEAVEN  ·  ALL'S RIGHT WITH THE WORLD     ///     特務機関ネルフ  ·  第3新東京市     ///     MAGI SYSTEM NOMINAL  ·  3 OF 3 ONLINE     ///     EVA-01 TEST TYPE  ·  CAGE 7  ·  LCL PRESSURE NORMAL     ///     人類補完計画     ///     "
        font.family: hud.jp
        font.pixelSize: 13 * hud.u
        font.letterSpacing: 1.5 * hud.u
        color: hud.lilac
        opacity: 0.85
      }
      Text {
        anchors.left: tick.right
        anchors.verticalCenter: parent.verticalCenter
        text: tick.text
        font: tick.font
        color: tick.color
        opacity: tick.opacity
      }
    }

    // ---- hazard stripes -----------------------------------------------------------
    Item {
      x: 90 * hud.u
      y: 790 * hud.u
      width: (1536 - 180) * hud.u
      height: 14 * hud.u
      clip: true
      Row {
        x: -20 * hud.u
        spacing: 0
        Repeater {
          model: Math.ceil(1536 / 28) + 2
          Item {
            width: 28 * hud.u
            height: 14 * hud.u
            Rectangle {
              width: 14 * hud.u
              height: 40 * hud.u
              color: hud.orange
              rotation: 45
              anchors.centerIn: parent
            }
          }
        }
      }
    }
    Text {
      x: (1536 - 90) * hud.u - width
      y: 808 * hud.u
      text: "NERV  ·  2026  ·  UNIT-13"
      font.family: hud.mono
      font.pixelSize: 9 * hud.u
      font.letterSpacing: 2 * hud.u
      color: hud.violet
    }
  }

  // moving scan band
  Rectangle {
    id: band
    width: parent.width
    height: 140 * hud.u
    gradient: Gradient {
      GradientStop { position: 0; color: Qt.rgba(0.62, 0.94, 0.10, 0) }
      GradientStop { position: 0.8; color: Qt.rgba(0.62, 0.94, 0.10, 0.045) }
      GradientStop { position: 0.9; color: Qt.rgba(0.62, 0.94, 0.10, 0.07) }
      GradientStop { position: 1; color: Qt.rgba(0.62, 0.94, 0.10, 0) }
    }
    y: -height + ((hud.clock / 7) % 1) * (hud.height + height)
  }

  // ---- title card ---------------------------------------------------------------
  TitleCard {
    id: card
    hud: hud
    anchors.fill: parent
    visible: hud.showCard
  }
  Timer {
    id: cardTimer
    interval: 75000
    repeat: true
    running: hud.running
    onTriggered: { hud.showCard = true; cardOff.restart() }
  }
  Timer {
    id: cardOff
    interval: 4200
    onTriggered: { hud.showCard = false; card.index++ }
  }

  // ---- power-on -----------------------------------------------------------------
  Rectangle {
    id: bootLine
    anchors.centerIn: parent
    width: 0
    height: 2 * hud.u
    color: hud.green
    opacity: 0
  }
  SequentialAnimation {
    running: true
    PropertyAction { target: bootLine; property: "opacity"; value: 1 }
    NumberAnimation { target: bootLine; property: "width"; to: hud.width; duration: 260; easing.type: Easing.OutCubic }
    ParallelAnimation {
      NumberAnimation { target: bootLine; property: "opacity"; to: 0; duration: 320 }
      NumberAnimation { target: design; property: "opacity"; to: 1; duration: 520; easing.type: Easing.OutCubic }
    }
  }
}
