import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// SEELE council lock HUD, nerv-unit-01 theme (v4, Dec 25 2026).
//
// Drawn by LockView.qml between the blurred wallpaper and the stock password
// field. Decorative only: enabled is false, so it never takes a click, a key
// or the focus away from the field. Everything is placed from the screen
// centre in units of u (u = 1 at 1536x864, i.e. 1920x1080 at scale 1.25), so
// nothing overlaps at any resolution or scale. It shows only when the current
// theme ships lock-hud.png, so every other theme keeps the stock lock.
//
// States: standby -> typing (each keystroke wakes the next SEELE member)
//         -> deliberating (amber sweep) -> denied (red 否決 flicker).
//
// Lives in ~/.config/omarchy/plugins/eva.lock; eva-lock-sync re-applies it
// on top of a fresh stock lock after Omarchy updates.
Item {
  id: hud
  objectName: "seeleHud"

  // The LockView this HUD decorates.
  property Item view

  enabled: false
  visible: bgImage.status === Image.Ready

  readonly property real u: Math.max(0.55, Math.min(width / 1536, height / 864))
  readonly property real cx: width / 2
  readonly property real cy: height / 2
  readonly property string themeUrl: Util.fileUrl(Commons.Color.currentThemePath)
  readonly property bool motion: Style.duration(1000) > 0
  readonly property bool live: visible && !!view && view.loadBackground

  readonly property color red: "#FF2E4C"
  readonly property color midRed: "#C21A3A"
  readonly property color amber: "#FB8C2A"
  readonly property color lilac: "#B194FA"
  readonly property color violet: "#6A35B8"
  readonly property color green: "#9EF01A"
  readonly property color paper: "#F2E6E8"
  readonly property string mono: "JetBrainsMono Nerd Font"
  readonly property string serif: "Noto Serif CJK JP"

  readonly property int typed: view && view.passwordText ? view.passwordText.length : 0
  readonly property int failures: view ? (view.failedAttempts || 0) : 0
  // 0 standby, 1 deliberating, 2 denied, 3 receiving (typing)
  readonly property int voteState: !view ? 0
    : (view.errorState ? 2 : (view.authenticatingPassword ? 1 : (typed > 0 ? 3 : 0)))
  readonly property color stateColor: voteState === 2 ? red : (voteState === 1 ? amber : midRed)

  readonly property real fieldTop: cy - (view ? view.fieldHeight : 67) / 2
  readonly property real fieldBottom: cy + (view ? view.fieldHeight : 67) / 2
  // The stock "fingerprint reader unavailable" notice sits under the field.
  readonly property real noticeRoom: view && view.fingerprintConfigured && view.fingerprintUnavailable ? 34 : 0
  readonly property real councilTop: fieldBottom + noticeRoom + 34 * u
  // The field keeps its size while the HUD scales, so on small screens the
  // slabs spread out far enough that the end ones clear the field's corners.
  readonly property real slabSpacing: Math.max(80 * u, ((view ? view.fieldWidth : 381) / 2 + 44 * u) / 3)

  property date now: new Date()
  property bool capsLock: false
  property string keymap: ""
  property int battery: -1
  property string batteryStatus: ""
  // 0..7 position of the deliberation sweep; 0..1 denial flicker.
  property real sweep: 0
  property real flicker: 1
  property real breath: 1
  property real kick: 0

  signal keystroke(int member)
  property int lastTyped: 0
  onTypedChanged: {
    if (typed > lastTyped) {
      keystroke((typed - 1) % 7)
      kick += 360 / 21
    }
    lastTyped = typed
  }
  onVoteStateChanged: {
    if (voteState === 2 && motion) flickerAnimation.restart()
    outerRing.requestPaint()
  }

  // ---- clocks and probes ------------------------------------------------------
  Timer {
    interval: 1000
    repeat: true
    running: hud.live
    triggeredOnStart: true
    onTriggered: hud.now = new Date()
  }

  // Caps Lock and the active layout of the main keyboard, as Hyprland reports
  // them. Polled only while the lock takes input.
  Process {
    id: keyboardProbe
    command: ["hyprctl", "devices", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var boards = JSON.parse(String(text || "{}")).keyboards || []
          var main = null
          for (var i = 0; i < boards.length; i++) if (boards[i].main) main = boards[i]
          if (!main && boards.length) main = boards[0]
          hud.capsLock = !!(main && main.capsLock)
          hud.keymap = main ? String(main.active_keymap || "") : ""
        } catch (e) {
          hud.capsLock = false
        }
      }
    }
  }
  Timer {
    interval: 1200
    repeat: true
    running: hud.live && hud.view.inputEnabled
    triggeredOnStart: true
    onTriggered: if (!keyboardProbe.running) keyboardProbe.running = true
  }

  Process {
    id: batteryProbe
    command: ["sh", "-c", "for b in /sys/class/power_supply/BAT*; do [ -r \"$b/capacity\" ] && { cat \"$b/capacity\" \"$b/status\"; exit; }; done"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var parts = String(text || "").trim().split("\n")
        var level = parseInt(parts[0])
        hud.battery = isNaN(level) ? -1 : level
        hud.batteryStatus = parts.length > 1 ? parts[1].trim() : ""
      }
    }
  }
  Timer {
    interval: 30000
    repeat: true
    running: hud.live
    triggeredOnStart: true
    onTriggered: if (!batteryProbe.running) batteryProbe.running = true
  }

  // ---- animations ---------------------------------------------------------------
  NumberAnimation on sweep {
    running: hud.live && hud.motion && hud.voteState === 1
    from: 0; to: 7; duration: 1260; loops: Animation.Infinite
  }
  SequentialAnimation {
    id: flickerAnimation
    NumberAnimation { target: hud; property: "flicker"; to: 0.25; duration: 60 }
    NumberAnimation { target: hud; property: "flicker"; to: 1; duration: 70 }
    NumberAnimation { target: hud; property: "flicker"; to: 0.35; duration: 60 }
    NumberAnimation { target: hud; property: "flicker"; to: 1; duration: 90 }
    PauseAnimation { duration: 80 }
    NumberAnimation { target: hud; property: "flicker"; to: 0.5; duration: 50 }
    NumberAnimation { target: hud; property: "flicker"; to: 1; duration: 120 }
  }
  SequentialAnimation on breath {
    running: hud.live && hud.motion
    loops: Animation.Infinite
    NumberAnimation { to: 0.72; duration: 2600; easing.type: Easing.InOutSine }
    NumberAnimation { to: 1; duration: 2600; easing.type: Easing.InOutSine }
  }

  function sweepLevel(index) {
    var d = (sweep - index + 7) % 7
    return Math.max(0, 1 - d / 2.2)
  }

  // ---- backdrop -------------------------------------------------------------------
  Image {
    id: bgImage
    anchors.fill: parent
    source: hud.view && hud.view.loadBackground ? hud.themeUrl + "/lock-hud.png?v=" + hud.view.backgroundVersion : ""
    fillMode: Image.PreserveAspectCrop
    cache: false
    smooth: true
  }

  // Slow scan beam.
  Rectangle {
    id: beam
    width: parent.width
    height: 140 * hud.u
    opacity: 0.55
    gradient: Gradient {
      GradientStop { position: 0.0; color: "transparent" }
      GradientStop { position: 0.85; color: Qt.rgba(0.42, 0.21, 0.72, 0.10) }
      GradientStop { position: 1.0; color: Qt.rgba(0.62, 0.94, 0.10, 0.10) }
    }
    NumberAnimation on y {
      running: hud.live && hud.motion
      from: -beam.height; to: hud.height; duration: 9000; loops: Animation.Infinite
    }
  }

  // Corner brackets.
  Repeater {
    model: 4
    delegate: Item {
      required property int index
      id: bracket
      readonly property bool atRight: index % 2 === 1
      readonly property bool atBottom: index >= 2
      width: 34 * hud.u
      height: 34 * hud.u
      x: atRight ? hud.width - width - 22 * hud.u : 22 * hud.u
      y: atBottom ? hud.height - height - 30 * hud.u : 22 * hud.u
      Rectangle { width: bracket.width; height: Math.max(1, 2 * hud.u); color: hud.violet; y: bracket.atBottom ? bracket.height - height : 0 }
      Rectangle { width: Math.max(1, 2 * hud.u); height: bracket.height; color: hud.violet; x: bracket.atRight ? bracket.width - width : 0 }
    }
  }

  // Vertical lore along the edges.
  Text {
    x: 34 * hud.u
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: "人\n類\n補\n完\n計\n画"
    lineHeight: 0.92
    color: hud.lilac
    opacity: 0.16
    font.family: hud.serif
    font.weight: Font.Black
    font.pixelSize: 34 * hud.u
  }
  Text {
    anchors.right: parent.right
    anchors.rightMargin: 34 * hud.u
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: "死\n海\n文\n書"
    lineHeight: 0.92
    color: hud.red
    opacity: 0.16
    font.family: hud.serif
    font.weight: Font.Black
    font.pixelSize: 34 * hud.u
  }

  // ---- the council ring ----------------------------------------------------------------
  Item {
    id: ringBox
    width: 660 * hud.u
    height: width
    x: hud.cx - width / 2
    y: hud.cy - height / 2

    // Outer bezel: 120 ticks, slow clockwise drift. Red when access is denied.
    Canvas {
      id: outerRing
      anchors.fill: parent
      opacity: hud.voteState === 2 ? hud.flicker : 1
      onWidthChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var c = width / 2
        var u = hud.u
        var r = c - 6 * u
        var col = hud.voteState === 2 ? "rgba(255,46,76,0.55)" : "rgba(177,148,250,0.30)"
        var hot = hud.voteState === 2 ? "rgba(255,46,76,0.95)" : "rgba(177,148,250,0.70)"
        ctx.lineWidth = Math.max(1, 1.4 * u)
        ctx.strokeStyle = col
        ctx.beginPath(); ctx.arc(c, c, r, 0, 2 * Math.PI); ctx.stroke()
        for (var i = 0; i < 120; i++) {
          var a = i * Math.PI / 60
          var major = i % 10 === 0
          var len = (major ? 16 : 6) * u
          ctx.strokeStyle = major ? hot : col
          ctx.lineWidth = Math.max(1, (major ? 2.2 : 1.1) * u)
          ctx.beginPath()
          ctx.moveTo(c + Math.cos(a) * (r - 2 * u), c + Math.sin(a) * (r - 2 * u))
          ctx.lineTo(c + Math.cos(a) * (r - 2 * u - len), c + Math.sin(a) * (r - 2 * u - len))
          ctx.stroke()
        }
        // Three MAGI notches.
        ctx.fillStyle = hud.voteState === 2 ? "rgba(255,46,76,0.9)" : "rgba(158,240,26,0.85)"
        for (var m = 0; m < 3; m++) {
          var b = -Math.PI / 2 + m * 2 * Math.PI / 3
          ctx.save()
          ctx.translate(c + Math.cos(b) * (r + 1 * u), c + Math.sin(b) * (r + 1 * u))
          ctx.rotate(b + Math.PI / 2)
          ctx.beginPath(); ctx.moveTo(-7 * u, -6 * u); ctx.lineTo(7 * u, -6 * u); ctx.lineTo(0, 6 * u); ctx.closePath(); ctx.fill()
          ctx.restore()
        }
      }
      RotationAnimator on rotation {
        running: hud.live && hud.motion
        from: 0; to: 360; duration: 180000; loops: Animation.Infinite
      }
    }

    // Inner dashed ring: drifts the other way and steps forward on each keystroke.
    Item {
      anchors.fill: parent
      rotation: hud.kick
      Behavior on rotation { enabled: hud.motion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

      Canvas {
        id: innerRing
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var c = width / 2
          var u = hud.u
          var r = c - 38 * u
          ctx.lineWidth = Math.max(1, 3 * u)
          ctx.strokeStyle = "rgba(106,53,184,0.55)"
          for (var i = 0; i < 21; i++) {
            var a0 = i * 2 * Math.PI / 21
            ctx.beginPath(); ctx.arc(c, c, r, a0, a0 + 2 * Math.PI / 21 * 0.62); ctx.stroke()
          }
          ctx.lineWidth = Math.max(1, 1 * u)
          ctx.strokeStyle = "rgba(177,148,250,0.18)"
          ctx.beginPath(); ctx.arc(c, c, r - 14 * u, 0, 2 * Math.PI); ctx.stroke()
        }
        RotationAnimator on rotation {
          running: hud.live && hud.motion
          from: 360; to: 0; duration: 120000; loops: Animation.Infinite
        }
      }
    }

    // Deliberation scanner: a bright amber arc racing round while MAGI checks.
    Canvas {
      id: scanner
      anchors.fill: parent
      visible: hud.voteState === 1
      onWidthChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        var c = width / 2
        var u = hud.u
        var r = c - 38 * u
        for (var k = 0; k < 12; k++) {
          ctx.strokeStyle = "rgba(251,140,42," + (0.08 + k * 0.07) + ")"
          ctx.lineWidth = Math.max(1, 5 * u)
          ctx.beginPath(); ctx.arc(c, c, r, k * 0.1, k * 0.1 + 0.11); ctx.stroke()
        }
      }
      RotationAnimator on rotation {
        running: scanner.visible && hud.motion
        from: 0; to: 360; duration: 1100; loops: Animation.Infinite
      }
    }
  }

  // ---- emblem and caption above the field --------------------------------------------
  Image {
    id: emblem
    anchors.horizontalCenter: parent.horizontalCenter
    height: Math.round(150 * hud.u)
    width: height
    y: caption.y - height - 10 * hud.u
    fillMode: Image.PreserveAspectFit
    source: hud.view && hud.view.loadBackground ? hud.themeUrl + "/lock-logo.png?v=" + hud.view.backgroundVersion : ""
    cache: false
    smooth: true
    mipmap: true
    opacity: hud.voteState === 2 ? hud.flicker : hud.breath
  }

  Text {
    id: caption
    anchors.horizontalCenter: parent.horizontalCenter
    y: hud.fieldTop - height - 18 * hud.u
    textFormat: Text.PlainText
    text: "SEELE 01  //  SOUND ONLY"
    color: hud.voteState === 2 ? hud.red : hud.midRed
    font.family: hud.mono
    font.weight: Font.Bold
    font.pixelSize: Math.round(16 * hud.u)
    font.letterSpacing: 5 * hud.u
  }

  // ---- the seven monoliths -----------------------------------------------------------
  // A shallow council arc under the field. While typing, each keystroke wakes
  // the next member; MAGI's check sweeps amber across them; a rejection
  // stamps all seven 否決.
  Repeater {
    id: council
    model: 7

    delegate: Item {
      id: slab
      required property int index
      readonly property int off: index - 3
      property real lit: 0
      readonly property real level: hud.voteState === 1 ? hud.sweepLevel(index)
        : (hud.voteState === 2 ? 1 : lit)
      readonly property color tone: hud.voteState === 1 ? hud.amber : (hud.voteState === 2 ? hud.red : hud.midRed)

      width: 60 * hud.u
      height: 116 * hud.u
      x: hud.cx + off * hud.slabSpacing - width / 2
      y: hud.councilTop - off * off * 4 * hud.u
      rotation: off * 3.2
      scale: 1 - Math.abs(off) * 0.035
      transformOrigin: Item.Bottom
      opacity: hud.voteState === 2 ? hud.flicker : 1

      Connections {
        target: hud
        function onKeystroke(member) {
          if (member !== slab.index) return
          if (hud.motion) wake.restart()
        }
      }
      NumberAnimation { id: wake; target: slab; property: "lit"; from: 1; to: 0; duration: 700; easing.type: Easing.OutCubic }

      // Glow halo when the member speaks.
      Rectangle {
        anchors.centerIn: parent
        width: parent.width + 14 * hud.u
        height: parent.height + 14 * hud.u
        radius: 4 * hud.u
        color: "transparent"
        border.color: slab.tone
        border.width: Math.max(1, 5 * hud.u)
        opacity: slab.level * 0.35
      }

      Rectangle {
        anchors.fill: parent
        gradient: Gradient {
          GradientStop { position: 0.0; color: "#2A0610" }
          GradientStop { position: 1.0; color: "#0A0206" }
        }
        border.color: slab.tone
        border.width: Math.max(1, 1.6 * hud.u)

        Rectangle {
          anchors.fill: parent
          anchors.margins: parent.border.width
          color: slab.tone
          opacity: hud.voteState === 2 ? 0.30 : 0.05 + slab.level * 0.42
        }
      }

      Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 9 * hud.u
        spacing: 0

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          text: "SEELE"
          color: slab.level > 0.5 ? hud.paper : slab.tone
          font.family: hud.mono
          font.weight: Font.Bold
          font.pixelSize: Math.max(7, Math.round(10 * hud.u))
          font.letterSpacing: 1 * hud.u
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          text: "0" + (slab.index + 1)
          color: slab.level > 0.5 ? hud.paper : slab.tone
          font.family: hud.serif
          font.weight: Font.Black
          font.pixelSize: Math.round(30 * hud.u)
        }
        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          textFormat: Text.PlainText
          text: hud.voteState === 2 ? "否決" : (hud.voteState === 1 ? "審議" : "SOUND ONLY")
          color: slab.tone
          font.family: hud.voteState === 0 || hud.voteState === 3 ? hud.mono : hud.serif
          font.weight: Font.Bold
          font.pixelSize: hud.voteState === 0 || hud.voteState === 3 ? Math.max(6, Math.round(7 * hud.u)) : Math.round(15 * hud.u)
        }
      }

      // Voice meter: jumps when the member speaks, flat otherwise.
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 9 * hud.u
        spacing: 3 * hud.u
        Repeater {
          model: [0.35, 0.7, 1.0, 0.6, 0.3]
          delegate: Rectangle {
            required property var modelData
            anchors.bottom: parent ? parent.bottom : undefined
            width: 4 * hud.u
            height: Math.max(2 * hud.u, 18 * hud.u * modelData * slab.level)
            color: slab.level > 0.05 ? slab.tone : Qt.rgba(slab.tone.r, slab.tone.g, slab.tone.b, 0.45)
          }
        }
      }
    }
  }

  Text {
    id: verdict
    anchors.horizontalCenter: parent.horizontalCenter
    y: hud.councilTop + 116 * hud.u + 20 * hud.u
    textFormat: Text.PlainText
    text: hud.voteState === 2 ? "ACCESS DENIED  ·  否決  ·  " + hud.failures
      : (hud.voteState === 1 ? "DELIBERATING  ·  審議中"
      : (hud.voteState === 3 ? "VOICEPRINT RECEIVING  ·  受信中" : "STATE YOUR AUTHORIZATION  ·  待機"))
    color: hud.stateColor
    opacity: hud.voteState === 2 ? hud.flicker : 1
    font.family: hud.mono
    font.weight: Font.Bold
    font.pixelSize: Math.round(13 * hud.u)
    font.letterSpacing: 4 * hud.u
  }

  // ---- top left: time -------------------------------------------------------------------
  Item {
    x: 70 * hud.u
    y: 46 * hud.u
    width: clockText.width + seconds.width
    height: clockColumn.height

    Column {
      id: clockColumn
      spacing: 2 * hud.u

      Text {
        id: clockText
        textFormat: Text.PlainText
        text: Qt.formatDateTime(hud.now, "HH:mm")
        color: hud.paper
        style: Text.Raised
        styleColor: "#000000"
        font.family: hud.serif
        font.weight: Font.Black
        font.pixelSize: Math.round(104 * hud.u)
      }
      Text {
        textFormat: Text.PlainText
        text: Qt.formatDateTime(hud.now, "dddd  ·  d MMMM yyyy").toUpperCase()
        color: hud.lilac
        font.family: hud.mono
        font.weight: Font.Bold
        font.pixelSize: Math.round(16 * hud.u)
        font.letterSpacing: 3 * hud.u
      }
      Item { width: 1; height: 4 * hud.u }
      Text {
        textFormat: Text.PlainText
        text: "人類補完計画  //  HUMAN INSTRUMENTALITY PROJECT"
        color: hud.red
        font.family: hud.mono
        font.weight: Font.Bold
        font.pixelSize: Math.round(12 * hud.u)
        font.letterSpacing: 2 * hud.u
      }
    }

    Text {
      id: seconds
      x: clockText.width + 8 * hud.u
      y: clockText.baselineOffset - baselineOffset
      textFormat: Text.PlainText
      text: Qt.formatDateTime(hud.now, "ss")
      color: hud.green
      font.family: hud.mono
      font.weight: Font.Bold
      font.pixelSize: Math.round(22 * hud.u)
    }
  }

  // ---- top right: the council ---------------------------------------------------------
  Column {
    anchors.right: parent.right
    anchors.rightMargin: 70 * hud.u
    y: 52 * hud.u
    spacing: 2 * hud.u

    Text {
      anchors.right: parent.right
      textFormat: Text.PlainText
      text: "SEELE"
      color: hud.paper
      style: Text.Raised
      styleColor: "#000000"
      font.family: hud.serif
      font.weight: Font.Black
      font.pixelSize: Math.round(66 * hud.u)
    }
    Text {
      anchors.right: parent.right
      textFormat: Text.PlainText
      text: "ゼーレ  //  SOUND ONLY"
      color: hud.red
      font.family: hud.serif
      font.weight: Font.Bold
      font.pixelSize: Math.round(20 * hud.u)
    }
    Item { width: 1; height: 4 * hud.u }
    Text {
      anchors.right: parent.right
      textFormat: Text.PlainText
      text: "COUNCIL IN SESSION  //  7 MEMBERS"
      color: hud.lilac
      font.family: hud.mono
      font.weight: Font.Bold
      font.pixelSize: Math.round(12 * hud.u)
      font.letterSpacing: 2 * hud.u
    }
    Text {
      anchors.right: parent.right
      textFormat: Text.PlainText
      visible: hud.failures > 0
      text: "FAILED AUTHORIZATIONS  ▸  " + hud.failures
      color: hud.red
      font.family: hud.mono
      font.weight: Font.Bold
      font.pixelSize: Math.round(12 * hud.u)
      font.letterSpacing: 2 * hud.u
    }
  }

  // ---- bottom left: MAGI + power --------------------------------------------------------
  Column {
    x: 70 * hud.u
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 52 * hud.u
    spacing: 7 * hud.u

    Row {
      spacing: 14 * hud.u
      Text {
        textFormat: Text.PlainText
        text: "MAGI"
        color: hud.lilac
        font.family: hud.mono
        font.weight: Font.Bold
        font.pixelSize: Math.round(12 * hud.u)
        font.letterSpacing: 3 * hud.u
      }
      Repeater {
        model: ["MELCHIOR-1", "BALTHASAR-2", "CASPER-3"]
        delegate: Row {
          required property var modelData
          required property int index
          spacing: 5 * hud.u
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 8 * hud.u
            height: width
            color: hud.voteState === 2 ? hud.red
              : (hud.voteState === 1 ? (hud.sweepLevel(index * 2) > 0.3 ? hud.amber : Qt.rgba(0.98, 0.55, 0.16, 0.3)) : hud.green)
          }
          Text {
            textFormat: Text.PlainText
            text: modelData
            color: hud.paper
            opacity: 0.75
            font.family: hud.mono
            font.pixelSize: Math.round(11 * hud.u)
            font.letterSpacing: 1 * hud.u
          }
        }
      }
    }

    Row {
      visible: hud.battery >= 0
      spacing: 10 * hud.u
      Text {
        textFormat: Text.PlainText
        text: "POWER"
        color: hud.lilac
        font.family: hud.mono
        font.weight: Font.Bold
        font.pixelSize: Math.round(12 * hud.u)
        font.letterSpacing: 3 * hud.u
      }
      Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2 * hud.u
        Repeater {
          model: 10
          delegate: Rectangle {
            required property int index
            width: 9 * hud.u
            height: 10 * hud.u
            readonly property bool filled: hud.battery > index * 10
            color: !filled ? Qt.rgba(0.42, 0.21, 0.72, 0.35)
              : (hud.battery <= 15 ? hud.red : (hud.battery <= 35 ? hud.amber : hud.green))
          }
        }
      }
      Text {
        textFormat: Text.PlainText
        text: hud.battery + "%  " + (hud.batteryStatus === "Charging" ? "UMBILICAL CABLE · CHARGING"
          : (hud.batteryStatus === "Discharging" ? "INTERNAL BATTERY" : "UMBILICAL CABLE"))
        color: hud.battery <= 15 && hud.batteryStatus === "Discharging" ? hud.red : hud.paper
        opacity: 0.8
        font.family: hud.mono
        font.pixelSize: Math.round(11 * hud.u)
        font.letterSpacing: 1 * hud.u
      }
    }
  }

  // ---- bottom right: keyboard ---------------------------------------------------------
  Column {
    anchors.right: parent.right
    anchors.rightMargin: 70 * hud.u
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 52 * hud.u
    spacing: 7 * hud.u

    Text {
      anchors.right: parent.right
      textFormat: Text.PlainText
      visible: hud.capsLock
      text: "▲ CAPS LOCK ENGAGED"
      color: hud.amber
      opacity: hud.breath
      font.family: hud.mono
      font.weight: Font.Bold
      font.pixelSize: Math.round(13 * hud.u)
      font.letterSpacing: 3 * hud.u
    }
    Text {
      anchors.right: parent.right
      textFormat: Text.PlainText
      visible: hud.keymap.length > 0
      text: "KEYMAP  ▸  " + hud.keymap.toUpperCase()
      color: hud.lilac
      font.family: hud.mono
      font.weight: Font.Bold
      font.pixelSize: Math.round(11 * hud.u)
      font.letterSpacing: 2 * hud.u
    }
  }
}
