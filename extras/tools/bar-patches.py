#!/usr/bin/env python3
"""NERV colour patches for clones of Omarchy's workspaces and clock bar widgets.

usage: bar-patches.py workspaces <Workspaces.qml>
       bar-patches.py clock <BarWidget.qml>

Both patches read optional colours from a [nerv] section in the current theme's
shell.toml (Commons.Color.pick("nerv.<key>")). A theme without that section gives the
stock look, so the clones are safe under any theme. Run by eva-shell-sync on a
fresh copy of the installed stock widget after every Omarchy update; exits
non-zero (and writes nothing) if the stock code no longer has the anchors.
"""
import sys

HELPER = '''  // NERV: optional colours from [nerv] in the theme's shell.toml; unset keys keep the stock look.
  function nervColor(key, fallback) {
    var v = Commons.Color.pick("nerv." + key, "")
    return v === "" ? fallback : Commons.Color.flatColor(v, fallback)
  }

'''


def swap(text, old, new, what):
    if text.count(old) != 1:
        sys.exit(f"{what}: expected exactly one anchor: {old.strip()[:70]!r}")
    return text.replace(old, new)


def workspaces(t):
    t = swap(t, "  readonly property real trailingGap:", HELPER + "  readonly property real trailingGap:", "workspaces")
    t = swap(
        t,
        "        opacity: occupied || shown ? 1 : 0.5\n",
        "        opacity: occupied || shown ? 1 : 0.5\n"
        "        // NERV: active = workspace-active, holding windows = workspace-occupied, empty = workspace-empty.\n"
        "        foreground: {\n"
        "          var base = root.bar ? root.bar.barForeground : Commons.Color.foreground\n"
        "          return shown ? root.nervColor(\"workspace-active\", base)\n"
        "            : (occupied ? root.nervColor(\"workspace-occupied\", base) : root.nervColor(\"workspace-empty\", base))\n"
        "        }\n",
        "workspaces",
    )
    return t


def clock(t):
    t = swap(
        t,
        "  WidgetButton {\n    id: button\n",
        HELPER
        + '''  // NERV: the horizontal label in two colours, the date in clock-date and any
  // h:mm token in clock-time. Only when the theme sets clock-time.
  readonly property bool nervTinted: !root.vertical && Commons.Color.pick("nerv.clock-time", "") !== ""
  readonly property string nervMarkup: {
    var esc = function(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
    var time = String(root.nervColor("clock-time", button.foreground))
    return String(root.displayText).split(" ").map(function(word) {
      return /\\d[:.]\\d/.test(word) ? "<font color=\\"" + time + "\\">" + esc(word) + "</font>" : esc(word)
    }).join("&nbsp;")
  }

  FontMetrics { id: nervMetrics; font: nervLabel.font }

  WidgetButton {
    id: button
''',
        "clock",
    )
    t = swap(
        t,
        "    labelVisible: !root.vertical\n",
        "    labelVisible: !root.vertical && !root.nervTinted\n"
        "    fixedWidth: root.nervTinted ? nervLabel.implicitWidth + button.scaledHorizontalMargin * 2 : -1\n",
        "clock",
    )
    t = swap(
        t,
        "    Column {\n      visible: root.vertical\n",
        '''    Text {
      id: nervLabel
      visible: root.nervTinted
      // StyledText for the <font> colour only; every piece of the date is escaped above.
      textFormat: Text.StyledText
      anchors.centerIn: parent
      anchors.verticalCenterOffset: (nervMetrics.descent - nervMetrics.ascent + nervMetrics.tightBoundingRect("0").height) / 2
      text: root.nervMarkup
      color: root.nervColor("clock-date", button.foreground)
      font.family: button.fontFamily
      font.pixelSize: button.fontSize
    }

    Column {
      visible: root.vertical
''',
        "clock",
    )
    return t


def commons_import(t):
    if "import qs.Commons as Commons\n" in t:
        return t
    return swap(t, "import qs.Commons\n", "import qs.Commons\nimport qs.Commons as Commons\n", "import")


kind, path = sys.argv[1], sys.argv[2]
src = open(path).read()
if "nervColor" in src:
    sys.exit(f"{path}: already patched")
src = commons_import(src)
out = {"workspaces": workspaces, "clock": clock}[kind](src)
open(path, "w").write(out)
print(f"patched {kind}: {path}")
