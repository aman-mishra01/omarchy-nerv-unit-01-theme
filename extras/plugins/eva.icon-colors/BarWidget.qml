import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// NERV icon colours. Draws nothing: it finds the other widgets on this bar and
// sets only the colour of each one's own bar button, from [nerv] icon-<id> in the
// theme's shell.toml (omarchy.audio -> icon-audio, a command module "hotspot" ->
// icon-hotspot). The widgets themselves stay Omarchy's stock code, so they keep
// every update; a widget with no key, or any theme without a [nerv] section, keeps
// the stock colour. eva.* widgets colour themselves and are left alone.
// If Omarchy reshapes its bar so a button can't be found, nothing changes.
BarWidget {
  id: root
  moduleName: "eva.icon-colors"
  visible: false
  implicitWidth: 0
  implicitHeight: 0

  // How many buttons the last pass coloured (shown by `omarchy agent look plugin`).
  property int coloured: 0
  property int passesLeft: 0

  function keyFor(name) {
    var n = String(name || "")
    if (n === "" || n.indexOf("eva.") === 0) return ""
    return n.indexOf("omarchy.") === 0 ? n.slice(8) : n
  }

  function isButton(item) {
    return item && item.foreground !== undefined && item.hasVisualContent !== undefined && item.bar !== undefined
  }

  function firstButton(item, depth) {
    if (!item || depth > 8) return null
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      if (isButton(kids[i])) return kids[i]
      var found = firstButton(kids[i], depth + 1)
      if (found) return found
    }
    return null
  }

  function colourFor(key, button) {
    var stock = button.bar ? button.bar.barForeground : Commons.Color.foreground
    var v = Commons.Color.pick("nerv.icon-" + key, "")
    return v === "" ? stock : Commons.Color.flatColor(v, stock)
  }

  function bind(key, button) {
    button.foreground = Qt.binding(function() { return root.colourFor(key, button) })
  }

  function pass() {
    var top = root
    while (top.parent) top = top.parent
    var count = 0
    var stack = [top]
    while (stack.length) {
      var item = stack.pop()
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) {
        var k = kids[i]
        if (!k || k === root) continue
        var key = typeof k.moduleName === "string" ? keyFor(k.moduleName) : ""
        if (key === "") { stack.push(k); continue }
        if (Commons.Color.pick("nerv.icon-" + key, "") === "") continue
        var button = isButton(k) ? k : firstButton(k, 0)
        if (button) { bind(key, button); count++ }
      }
    }
    coloured = count
  }

  // Widgets arrive over the first seconds and are rebuilt when the layout or theme
  // changes, so a change runs a few passes and then the timer stops again.
  function schedule() { passesLeft = 4; passTimer.interval = 250; passTimer.restart() }

  Timer {
    id: passTimer
    repeat: false
    onTriggered: {
      root.pass()
      root.passesLeft--
      if (root.passesLeft > 0) { interval = interval * 3; restart() }
    }
  }

  Component.onCompleted: schedule()
  onBarChanged: schedule()
  Connections {
    target: root.bar
    ignoreUnknownSignals: true
    function onLayoutConfigChanged() { root.schedule() }
  }
  Connections {
    target: Commons.Color
    function onShellValuesChanged() { root.schedule() }
  }
}
