import QtQuick

// Seven-segment readout in the style of the EVA internal-power countdown.
// Paints `text` (digits, ':' and ' ') with unlit "ghost" segments behind the
// lit ones. Repaints only when the text or size changes.
Canvas {
  id: seg

  property string text: "00:00"
  property real digitHeight: 100
  property color color: "#FB8C2A"
  property color core: "#FFC27A"
  property real ghostAlpha: 0.08
  property real glow: digitHeight * 0.16
  property real skew: 0.07

  readonly property real digitWidth: digitHeight * 0.52
  readonly property real thick: digitHeight * 0.115
  readonly property real gap: thick * 0.16
  readonly property real spacing: digitHeight * 0.13
  readonly property real colonWidth: digitHeight * 0.22
  readonly property real pad: glow * 1.2

  function advance(ch) { return ch === ":" ? colonWidth : digitWidth + spacing }

  implicitHeight: digitHeight + pad * 2
  implicitWidth: {
    var w = 0
    for (var i = 0; i < text.length; i++) w += advance(text[i])
    return w + pad * 2 + digitHeight * skew
  }
  width: implicitWidth
  height: implicitHeight

  onTextChanged: requestPaint()
  onDigitHeightChanged: requestPaint()
  onColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()

  readonly property var map: ({
    "0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc",
    "5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg",
    "-": "g", " ": ""
  })

  function hseg(ctx, x0, x1, y, t) {
    ctx.moveTo(x0, y)
    ctx.lineTo(x0 + t / 2, y - t / 2)
    ctx.lineTo(x1 - t / 2, y - t / 2)
    ctx.lineTo(x1, y)
    ctx.lineTo(x1 - t / 2, y + t / 2)
    ctx.lineTo(x0 + t / 2, y + t / 2)
    ctx.closePath()
  }

  function vseg(ctx, x, y0, y1, t) {
    ctx.moveTo(x, y0)
    ctx.lineTo(x + t / 2, y0 + t / 2)
    ctx.lineTo(x + t / 2, y1 - t / 2)
    ctx.lineTo(x, y1)
    ctx.lineTo(x - t / 2, y1 - t / 2)
    ctx.lineTo(x - t / 2, y0 + t / 2)
    ctx.closePath()
  }

  function segPath(ctx, s, ox, oy) {
    var w = digitWidth, h = digitHeight, t = thick, g = gap
    var l = ox + t / 2, r = ox + w - t / 2
    var top = oy + t / 2, mid = oy + h / 2, bot = oy + h - t / 2
    switch (s) {
    case "a": hseg(ctx, l + g, r - g, top, t); break
    case "g": hseg(ctx, l + g, r - g, mid, t); break
    case "d": hseg(ctx, l + g, r - g, bot, t); break
    case "f": vseg(ctx, l, top + g, mid - g, t); break
    case "b": vseg(ctx, r, top + g, mid - g, t); break
    case "e": vseg(ctx, l, mid + g, bot - g, t); break
    case "c": vseg(ctx, r, mid + g, bot - g, t); break
    }
  }

  function paintDigit(ctx, ch, ox, oy) {
    var lit = map[ch] !== undefined ? map[ch] : ""
    var all = "abcdefg"
    // ghosts
    ctx.shadowBlur = 0
    ctx.fillStyle = Qt.rgba(color.r, color.g, color.b, ghostAlpha)
    ctx.beginPath()
    for (var i = 0; i < all.length; i++) if (lit.indexOf(all[i]) < 0) segPath(ctx, all[i], ox, oy)
    ctx.fill()
    if (!lit.length) return
    // lit, with glow
    ctx.shadowColor = color
    ctx.shadowBlur = glow
    ctx.fillStyle = color
    ctx.beginPath()
    for (var j = 0; j < lit.length; j++) segPath(ctx, lit[j], ox, oy)
    ctx.fill()
    // hot core
    ctx.shadowBlur = 0
    ctx.strokeStyle = core
    ctx.lineWidth = Math.max(1, thick * 0.12)
    ctx.stroke()
  }

  function paintColon(ctx, ox, oy) {
    var s = thick * 0.95
    var x = ox + colonWidth / 2 - s / 2
    ctx.shadowColor = color
    ctx.shadowBlur = glow
    ctx.fillStyle = color
    ctx.fillRect(x, oy + digitHeight * 0.30 - s / 2, s, s)
    ctx.fillRect(x, oy + digitHeight * 0.70 - s / 2, s, s)
    ctx.shadowBlur = 0
  }

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    ctx.clearRect(0, 0, width, height)
    // slant like the on-screen countdown
    ctx.setTransform(1, 0, -skew, 1, skew * (pad + digitHeight), 0)
    var x = pad
    for (var i = 0; i < text.length; i++) {
      var ch = text[i]
      if (ch === ":") paintColon(ctx, x, pad)
      else paintDigit(ctx, ch, x, pad)
      x += advance(ch)
    }
  }
}
